import 'package:material_ui/material_ui.dart';

import '../app_routes.dart';
import '../app_services.dart';
import '../data.dart';
import '../domain/report/report.dart';
import '../utils/date_format.dart';
import '../widgets/app_nav.dart';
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
  String? _preview;

  /// The records the AI may summarise. Staff names are not included here and
  /// would be dropped by the payload builder anyway (NFR12).
  AiReviewArgs _buildArgs() {
    final session = AppData.currentSession;
    return AiReviewArgs(
      title: 'Daily report',
      kind: ReportKind.daily,
      date: AppServices.reportDate,
      stock: _includeCounts
          ? <Map<String, Object?>>[
              for (final line in session.lines)
                <String, Object?>{
                  'medicine': line.medicine,
                  'expected': line.expected,
                  if (line.counted != null) 'counted': line.counted,
                  if (line.difference != null) 'difference': line.difference,
                },
            ]
          : const <Map<String, Object?>>[],
      activities: _includeActivities
          ? <Map<String, Object?>>[
              for (final a in AppData.activities)
                <String, Object?>{
                  'time': a.time,
                  'type': a.type,
                  'description': a.description,
                },
            ]
          : const <Map<String, Object?>>[],
      tasks: _includeTasks
          ? <Map<String, Object?>>[
              for (final t in AppData.openTasks)
                <String, Object?>{
                  'title': t.title,
                  'status': t.status,
                  'due': isoDay(t.due),
                  'priority': t.priority,
                },
            ]
          : const <Map<String, Object?>>[],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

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
              const TextField(
                readOnly: true,
                decoration: InputDecoration(
                  labelText: 'Period',
                  hintText: '14 Nov 2026 to 14 Nov 2026',
                ),
              ),
              const SizedBox(height: 16),
              Text('Include', style: Theme.of(context).textTheme.titleMedium),
              CheckboxListTile(
                dense: true,
                value: _includeCounts,
                title: const Text('Stock counts (FR1 to FR4)'),
                onChanged: (v) =>
                    setState(() => _includeCounts = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                value: _includeActivities,
                title: const Text('Daily activities (FR5)'),
                onChanged: (v) =>
                    setState(() => _includeActivities = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                value: _includeTasks,
                title: const Text('Tasks (FR6)'),
                onChanged: (v) => setState(() => _includeTasks = v ?? true),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final result = await Navigator.pushNamed(
                    context,
                    AppRoutes.aiReview,
                    arguments: _buildArgs(),
                  );
                  if (result is String) {
                    setState(() => _preview = result);
                  }
                },
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Generate draft with AI'),
              ),
              const SizedBox(height: 16),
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
                child: Text(
                  _preview ?? 'No report generated yet.',
                  style: TextStyle(
                    fontSize: 13,
                    color: _preview == null ? colors.onSurfaceVariant : null,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _preview == null ? null : () => _toast(
                        'Report saved',
                      ),
                      child: const Text('Save report'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _preview == null ? null : () => _toast(
                        'PDF export is not wired up in the prototype',
                      ),
                      child: const Text('Export PDF'),
                    ),
                  ),
                ],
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
