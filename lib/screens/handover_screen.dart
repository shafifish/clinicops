import 'package:material_ui/material_ui.dart';

import '../app_routes.dart';
import '../app_services.dart';
import '../domain/report/report.dart';
import '../domain/stock/latest_stock.dart';
import '../domain/stock/stock_session.dart';
import '../domain/task/task.dart';
import '../utils/date_format.dart';
import '../services/handover_service.dart';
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
  final Set<String> _selectedTasks = {};
  bool _saving = false;

  /// Unfinished tasks from FR6. Loaded once when the screen opens.
  List<Task> _open = const [];


  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    try {
      final all = await AppServices.instance.tasks.listTasks();
      if (!mounted) return;
      setState(() {
        _open = all.where((t) => t.isUnfinished).toList()
          ..sort((a, b) => a.due.compareTo(b.due));
      });
    } on Exception {
      // The handover still works on notes alone if tasks cannot load.
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  List<Task> get _selectedTaskRecords =>
      _open.where((task) => _selectedTasks.contains(task.title)).toList();

  List<Map<String, Object?>> get _selectedTaskData => [
    for (final task in _selectedTaskRecords)
      {
        'title': task.title,
        'status': task.statusLabel,
        'due': isoDay(task.due),
        'priority': task.priority.label,
        'assignee': task.assignee,
      },
  ];

  /// Builds the AI review arguments. Only the differences from today's newest
  /// finished stock count are sent (read from the saved stock history).
  AiReviewArgs _buildArgs(List<StockSessionLine> stockLines) {
    final note = _notes.text.trim();

    return AiReviewArgs(
      title: 'Handover note',
      kind: ReportKind.handover,
      date: AppServices.reportDate,
      stock: stockAiRows(stockLines.where((line) => line.isDiscrepancy)),
      tasks: _selectedTaskData,
      note: note.isEmpty ? null : note,
    );
  }

  Future<void> _draftWithAi() async {
    List<StockSessionLine> stockLines;
    try {
      stockLines = await latestCountLinesOn(
        AppServices.instance.stockHistory,
        AppServices.reportDate,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not read the stock count for today. Try again.'),
        ),
      );
      return;
    }
    if (!mounted) return;

    await Navigator.pushNamed(
      context,
      AppRoutes.aiReview,
      arguments: _buildArgs(stockLines),
    );
  }

  Future<void> _saveHandover() async {
    final note = _notes.text.trim();

    if (note.isEmpty && _selectedTasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter handover notes or select at least one task.'),
        ),
      );
      return;
    }

    final service = AppServices.instance.handoverService;

    if (service == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Handover service is unavailable.')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await service.saveHandover(
        shift: _shift,
        notes: note,
        selectedTasks: _selectedTaskData,
        createdBy: AppServices.instance.userId,
      );

      if (!mounted) return;

      _notes.clear();
      setState(() {
        _selectedTasks.clear();
        _saving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Handover saved successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() => _saving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save handover: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final open = _open;
    final service = AppServices.instance.handoverService;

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
                  Text(
                    MaterialLocalizations.of(context)
                        .formatMediumDate(DateTime.now()),
                  ),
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
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _shift = value);
                      }
                    },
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
                    child: CheckboxListTile(
                      value: _selectedTasks.contains(task.title),
                      onChanged: (selected) {
                        setState(() {
                          if (selected == true) {
                            _selectedTasks.add(task.title);
                          } else {
                            _selectedTasks.remove(task.title);
                          }
                        });
                      },
                      title: Text(task.title),
                      subtitle: Text(
                        '${task.assignee} • ${task.priority.label} priority',
                      ),
                      secondary: Text(
                        task.isOverdue ? 'Overdue' : task.statusLabel,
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
                      onPressed: _draftWithAi,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Draft with AI'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _saveHandover,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save handover'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),

              Text(
                'Previously saved handovers',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),

              if (service == null)
                const Text('Handover service is unavailable.')
              else
                StreamBuilder<List<HandoverRecord>>(
                  stream: service.watchHandovers(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text('Unable to retrieve saved handovers.');
                    }

                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final records = snapshot.data ?? [];

                    if (records.isEmpty) {
                      return const Text('No saved handovers yet.');
                    }

                    return Column(
                      children: [
                        for (final record in records)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(record.shift),
                              subtitle: Text(
                                [
                                  if (record.notes.isNotEmpty) record.notes,
                                  if (record.selectedTasks.isEmpty)
                                    'No tasks selected',
                                  ...record.selectedTasks.map(
                                    (task) =>
                                        '• ${task['title'] ?? 'Untitled task'}',
                                  ),
                                  isoDay(record.createdAt),
                                ].join('\n'),
                              ),
                              isThreeLine: true,
                            ),
                          ),
                      ],
                    );
                  },
                ),

              const SizedBox(height: 12),

              Text(
                'Draft with AI opens the review screen. AI-generated '
                'content is not saved until it is approved.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
