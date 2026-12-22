import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_services.dart';
import '../domain/report/report.dart';
import '../domain/report/report_history.dart';
import '../utils/date_format.dart';
import '../services/report_pdf_service.dart';

/// UI-08 Report History (FR10). Newest first, filter by type, search by date.
class ReportHistoryScreen extends StatefulWidget {
  const ReportHistoryScreen({super.key});

  @override
  State<ReportHistoryScreen> createState() => _ReportHistoryScreenState();
}

class _ReportHistoryScreenState extends State<ReportHistoryScreen> {
  late Future<List<Report>> _future;
  ReportKind? _kind;
  String _search = '';

  final ReportPdfService _pdfService = ReportPdfService();

  @override
  void initState() {
    super.initState();
    _future = context.read<AppServices>().repository.listReports();
  }

  void _reload() {
    setState(() {
      _future = context.read<AppServices>().repository.listReports();
    });
  }

  bool _matchesSearch(Report r) {
    if (_search.isEmpty) return true;
    return formatDay(r.date).toLowerCase().contains(_search) ||
        isoDay(r.date).contains(_search);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Report History')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Search by date',
                  hintText: 'For example 13 Nov or 2026-11-13',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) =>
                    setState(() => _search = value.trim().toLowerCase()),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _kind == null,
                    onSelected: (_) => setState(() => _kind = null),
                  ),
                  ChoiceChip(
                    label: const Text('Daily'),
                    selected: _kind == ReportKind.daily,
                    onSelected: (_) => setState(() => _kind = ReportKind.daily),
                  ),
                  ChoiceChip(
                    label: const Text('Handover'),
                    selected: _kind == ReportKind.handover,
                    onSelected: (_) =>
                        setState(() => _kind = ReportKind.handover),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<Report>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          const Text('Reports could not be loaded.'),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    );
                  }
                  final reports = filterReports(
                    snapshot.data ?? const <Report>[],
                    kind: _kind,
                  ).where(_matchesSearch).toList();

                  if (reports.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: Text('No saved reports match')),
                    );
                  }
                  return Column(
                    children: [
                      for (final report in reports)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(report.title),
                            subtitle: Text(
                              '${formatDay(report.date)} - ${report.typeLabel}'
                              ' - ${report.statusLabel}'
                              '${report.approvedBy == null ? '' : ' by ${report.approvedBy}'}',
                            ),
                            trailing: const Chip(
                              label: Text(
                                'PDF',
                                style: TextStyle(fontSize: 11),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            onTap: () => _open(report),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Owner and staff can open a saved report or export it again '
                '(FR9).',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(Report report) {
    final approver = report.approvedBy;
    final approvedAt = report.approvedAt;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${report.title}, ${formatDay(report.date)}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${report.typeLabel} - ${report.statusLabel}',
                style: const TextStyle(fontSize: 12),
              ),
              if (approver != null && approvedAt != null)
                Text(
                  'Approved by $approver on ${formatDay(approvedAt)}',
                  style: const TextStyle(fontSize: 12),
                ),
              const SizedBox(height: 12),
              Text(report.body, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),

        actions: [
          TextButton.icon(
            onPressed: () => _exportPdf(report),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Export PDF'),
          ),
          TextButton.icon(
            onPressed: () => _sharePdf(report),
            icon: const Icon(Icons.share),
            label: const Text('Share PDF'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportPdf(Report report) async {
    try {
      await _pdfService.previewPdf(report);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not export PDF. Please try again. $error'),
          ),
        );
    }
  }

  Future<void> _sharePdf(Report report) async {
    try {
      await _pdfService.sharePdf(report);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not share PDF. Please try again. $error'),
          ),
        );
    }
  }
}
