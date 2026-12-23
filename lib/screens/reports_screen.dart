import 'package:material_ui/material_ui.dart';

import '../app_routes.dart';
import '../app_services.dart';
import '../data.dart';
import '../domain/report/report.dart';
import '../domain/stock/latest_stock.dart';
import '../domain/stock/stock_session.dart';
import '../utils/date_format.dart';
import '../widgets/app_nav.dart';
import '../services/report_pdf_service.dart';
import 'ai_review_screen.dart';

/// UI-06 Reports (FR8 generation, FR9 PDF export).
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _includeCounts = true;
  bool _includeActivities = true;
  bool _includeTasks = true;

  DateTimeRange? _selectedPeriod;
  Report? _standardReport;

  String? _preview;
  bool _isSaving = false;

  final ReportPdfService _pdfService = ReportPdfService();

  Future<List<({StockSessionSummary session, List<StockSessionLine> lines})>>
  _loadStockRecords() async {
    final page = await AppServices.instance.stockHistory.watchSessions().first;

    final start = DateTime(_startDate.year, _startDate.month, _startDate.day);

    final endExclusive = DateTime(
      _endDate.year,
      _endDate.month,
      _endDate.day + 1,
    );

    final matchingSessions = page.sessions.where((session) {
      return !session.date.isBefore(start) &&
          session.date.isBefore(endExclusive);
    }).toList();

    final records =
        <({StockSessionSummary session, List<StockSessionLine> lines})>[];

    for (final session in matchingSessions) {
      final lines = await AppServices.instance.stockHistory.linesFor(
        session.id,
      );

      records.add((session: session, lines: lines));
    }

    return records;
  }

  DateTime get _startDate => _selectedPeriod?.start ?? DateTime.now();

  DateTime get _endDate => _selectedPeriod?.end ?? DateTime.now();

  Future<void> _selectPeriod() async {
    final today = DateTime.now();

    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange:
          _selectedPeriod ?? DateTimeRange(start: today, end: today),
    );

    if (result != null) {
      setState(() {
        _selectedPeriod = result;
        _standardReport = null;
        _preview = null;
      });
    }
  }

  /// Builds a Standard report using saved stock history and available
  /// prototype data for activities and unfinished tasks.
  ///
  /// NOTE: Only stock records are currently retrieved from Firestore
  /// and filtered by the selected reporting period. Activities and
  /// tasks still use prototype in-memory data.
  Future<void> _generateStandardReport() async {
    try {
      final stockRecords = _includeCounts
          ? await _loadStockRecords()
          : <({StockSessionSummary session, List<StockSessionLine> lines})>[];

      if (!mounted) return;

      final activities = _includeActivities ? AppData.activities : [];
      final tasks = _includeTasks ? AppData.openTasks : [];

      if (stockRecords.isEmpty && activities.isEmpty && tasks.isEmpty) {
        _toast('No records available for the selected report sections.');
        return;
      }

      final period = '${isoDay(_startDate)} to ${isoDay(_endDate)}';
      final buffer = StringBuffer();

      buffer.writeln('STANDARD DAILY REPORT');
      buffer.writeln('Reporting period: $period');
      buffer.writeln('');
      buffer.writeln('1. STOCK COUNTS');

      if (!_includeCounts) {
        buffer.writeln('Stock counts were not selected.');
      } else if (stockRecords.isEmpty) {
        buffer.writeln('No completed stock sessions found for this period.');
      } else {
        for (final record in stockRecords) {
          buffer.writeln('Session date: ${isoDay(record.session.date)}');

          for (final line in record.lines) {
            buffer.writeln(
              '- ${line.medicineName}: '
              'Expected ${line.expectedQuantity}, '
              'Counted ${line.countedQuantity}, '
              'Difference ${line.difference}',
            );
          }

          buffer.writeln('');
        }
      }

      buffer.writeln('');
      buffer.writeln('2. DAILY ACTIVITIES');

      if (activities.isEmpty) {
        buffer.writeln('No activity records included.');
      } else {
        for (final activity in activities) {
          buffer.writeln(
            '- ${activity.time} | '
            '${activity.type}: ${activity.description}',
          );
        }
      }

      buffer.writeln('');
      buffer.writeln('3. UNFINISHED TASKS');

      if (tasks.isEmpty) {
        buffer.writeln('No unfinished tasks included.');
      } else {
        for (final task in tasks) {
          buffer.writeln(
            '- ${task.title} | '
            'Status: ${task.status} | '
            'Priority: ${task.priority} | '
            'Due: ${isoDay(task.due)}',
          );
        }
      }

      buffer.writeln('');
      buffer.writeln(
        'Note: Stock counts are retrieved from saved stock history and '
        'filtered by the reporting period. Activities and tasks still use '
        'prototype in-memory data and are not filtered by the reporting period.',
      );

      final report = Report(
        id: 'standard-${DateTime.now().microsecondsSinceEpoch}',
        kind: ReportKind.daily,
        date: _endDate,
        reportingPeriod: period,
        type: ReportType.standard,
        status: ReportStatus.saved,
        body: buffer.toString(),
        createdBy: AppServices.instance.userId,
      );

      setState(() {
        _standardReport = report;
        _preview = report.body;
      });

      _toast('Standard report generated. Review it before saving.');
    } catch (error) {
      if (!mounted) return;
      _toast('Could not generate report. Please try again.');
    }
  }

  Future<void> _saveStandardReport() async {
    final report = _standardReport;

    if (report == null || _isSaving) return;

    setState(() => _isSaving = true);

    try {
      await AppServices.instance.repository.saveStandard(report);

      if (!mounted) return;

      setState(() {
        _standardReport = null;
        _isSaving = false;
      });

      _toast('Standard report saved successfully.');
    } catch (error) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      _toast('Could not save report. Please try again.');
    }
  }

  Future<void> _exportPdf() async {
    final report = _standardReport;

    if (report == null) {
      _toast('Generate a Standard report first.');
      return;
    }

    try {
      await _pdfService.previewPdf(report);
    } catch (error) {
      if (!mounted) return;
      _toast('Could not export PDF. Please try again.');
    }
  }

  /// The records the AI may summarise.
  /// Staff names are not included (NFR12).
  ///
  /// [stockLines] are the lines of today's newest finished stock count, read
  /// from the saved stock history (not the demo data).
  AiReviewArgs _buildArgs(List<StockSessionLine> stockLines) {
    return AiReviewArgs(
      title: 'Daily report',
      kind: ReportKind.daily,
      date: AppServices.reportDate,
      stock: _includeCounts ? stockAiRows(stockLines) : const [],
      activities: _includeActivities
          ? <Map<String, Object?>>[
              for (final activity in AppData.activities)
                <String, Object?>{
                  'time': activity.time,
                  'type': activity.type,
                  'description': activity.description,
                },
            ]
          : const <Map<String, Object?>>[],
      tasks: _includeTasks
          ? <Map<String, Object?>>[
              for (final task in AppData.openTasks)
                <String, Object?>{
                  'title': task.title,
                  'status': task.status,
                  'due': isoDay(task.due),
                  'priority': task.priority,
                },
            ]
          : const <Map<String, Object?>>[],
    );
  }

  Future<void> _generateAiDraft() async {
    setState(() {
      _standardReport = null;
      _preview = null;
    });

    var stockLines = const <StockSessionLine>[];
    if (_includeCounts) {
      try {
        stockLines = await latestCountLinesOn(
          AppServices.instance.stockHistory,
          AppServices.reportDate,
        );
      } catch (_) {
        if (!mounted) return;
        _toast('Could not read the stock count for today. Please try again.');
        return;
      }
      if (!mounted) return;
      if (stockLines.isEmpty) {
        _toast(
          'No finished stock count today, so the draft has no stock section.',
        );
      }
    }

    final result = await Navigator.pushNamed(
      context,
      AppRoutes.aiReview,
      arguments: _buildArgs(stockLines),
    );

    if (!mounted) return;

    if (result is String) {
      setState(() => _preview = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final periodLabel = '${isoDay(_startDate)} to ${isoDay(_endDate)}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            tooltip: 'Report history',
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.reportHistory),
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      bottomNavigationBar: const AppNav(current: 3),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Data notice: Stock counts use saved stock history. '
                'Activities and tasks still use in-memory demo data.',
                style: TextStyle(color: Colors.orange),
              ),
              const SizedBox(height: 16),

              OutlinedButton.icon(
                onPressed: _selectPeriod,
                icon: const Icon(Icons.calendar_month),
                label: Text('Period: $periodLabel'),
              ),

              const SizedBox(height: 16),

              Text('Include', style: Theme.of(context).textTheme.titleMedium),

              CheckboxListTile(
                dense: true,
                value: _includeCounts,
                title: const Text('Stock counts (FR1 to FR4)'),
                onChanged: (value) => setState(() {
                  _includeCounts = value ?? true;
                  _standardReport = null;
                  _preview = null;
                }),
              ),

              CheckboxListTile(
                dense: true,
                value: _includeActivities,
                title: const Text('Daily activities (FR5)'),
                onChanged: (value) => setState(() {
                  _includeActivities = value ?? true;
                  _standardReport = null;
                  _preview = null;
                }),
              ),

              CheckboxListTile(
                dense: true,
                value: _includeTasks,
                title: const Text('Tasks (FR6)'),
                onChanged: (value) => setState(() {
                  _includeTasks = value ?? true;
                  _standardReport = null;
                  _preview = null;
                }),
              ),

              const SizedBox(height: 12),

              FilledButton.icon(
                onPressed: _generateStandardReport,
                icon: const Icon(Icons.description),
                label: const Text('Generate Standard report'),
              ),

              const SizedBox(height: 8),

              OutlinedButton.icon(
                onPressed: _generateAiDraft,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Generate draft with AI'),
              ),

              const SizedBox(height: 20),

              Text('Preview', style: Theme.of(context).textTheme.titleMedium),

              const SizedBox(height: 6),

              Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 110),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: colors.outlineVariant),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  _preview ?? 'No report generated yet.',
                  style: TextStyle(
                    fontSize: 13,
                    color: _preview == null ? colors.onSurfaceVariant : null,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              OutlinedButton.icon(
                onPressed: _standardReport == null || _isSaving
                    ? null
                    : _saveStandardReport,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(_isSaving ? 'Saving...' : 'Save Standard report'),
              ),

              const SizedBox(height: 8),

              OutlinedButton.icon(
                onPressed: _standardReport == null ? null : _exportPdf,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Export PDF'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
