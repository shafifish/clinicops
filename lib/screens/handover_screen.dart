import 'package:material_ui/material_ui.dart';

import '../app_routes.dart';
import '../app_services.dart';
import '../data.dart';
import '../domain/report/report.dart';
import '../utils/date_format.dart';
import 'ai_review_screen.dart';

/// UI-05 Shift Handover (FR7).
class HandoverScreen extends StatefulWidget {
  const HandoverScreen({super.key});

  @override
  State<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends State<HandoverScreen> {
  final _notes = TextEditingController();
  String _shift = 'Morning to Evening';

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  /// Unfinished tasks, stock rows with a difference, and the staff note.
  AiReviewArgs _buildArgs() {
    final session = AppData.currentSession;
    final note = _notes.text.trim();
    return AiReviewArgs(
      title: 'Handover note',
      kind: ReportKind.handover,
      date: AppServices.reportDate,
      stock: <Map<String, Object?>>[
        for (final line in session.lines)
          if (line.difference != null && line.difference != 0)
            <String, Object?>{
              'medicine': line.medicine,
              'expected': line.expected,
              'counted': line.counted,
              'difference': line.difference,
            },
      ],
      tasks: <Map<String, Object?>>[
        for (final t in AppData.openTasks)
          <String, Object?>{
            'title': t.title,
            'status': t.status,
            'due': isoDay(t.due),
            'priority': t.priority,
          },
      ],
      note: note.isEmpty ? null : note,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final open = AppData.openTasks;

    return Scaffold(
      appBar: AppBar(title: const Text('Shift Handover')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('14 Nov 2026'),
                  DropdownButton<String>(
                    value: _shift,
                    items: const [
                      DropdownMenuItem(
                        value: 'Morning to Evening',
                        child: Text('Morning to Evening'),
                      ),
                      DropdownMenuItem(
                        value: 'Evening to Morning',
                        child: Text('Evening to Morning'),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => _shift = value ?? _shift),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Handover notes',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Unfinished tasks (from FR6)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (open.isEmpty)
                const Text('Nothing outstanding.')
              else
                for (final task in open)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      dense: true,
                      title: Text(task.title),
                      trailing: Text(
                        task.isOverdue ? 'Overdue' : task.status,
                        style: TextStyle(
                          fontSize: 12,
                          color: task.isOverdue ? colors.error : null,
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.aiReview,
                        arguments: _buildArgs(),
                      ),
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Draft with AI'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Handover saved')),
                        );
                      },
                      child: const Text('Save handover'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Draft with AI opens the review screen. Nothing is saved '
                'until it is approved.',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
