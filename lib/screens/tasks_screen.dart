import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../domain/task/task.dart';
import '../domain/task/task_repository.dart';
import '../widgets/app_nav.dart';

/// UI-04 Task Management (FR6).
///
/// Reads and writes through AppServices.tasks, so the in-memory repository
/// and the Firestore one both work without changing this screen.
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  /// null means "All".
  TaskStatus? _filter;
  late Future<List<Task>> _tasks;

  TaskRepository get _repo => AppServices.instance.tasks;

  @override
  void initState() {
    super.initState();
    _tasks = _repo.listTasks();
  }

  void _reload() => setState(() => _tasks = _repo.listTasks());

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setStatus(Task task, TaskStatus status) async {
    try {
      await _repo.updateStatus(task.id, status);
      _reload();
      _say('${task.title}: ${status.label}');
    } on TaskRepositoryException catch (e) {
      _say(e.message);
    }
  }

  Future<void> _addTask() async {
    final staff = AppServices.instance.staffNames;
    final title = TextEditingController();
    final description = TextEditingController();
    var assignee = staff.isEmpty ? '' : staff.first;
    var due = DateTime.now().add(const Duration(days: 1));
    var priority = TaskPriority.medium;
    var problems = <TaskProblem>[];

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add task'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: InputDecoration(
                    labelText: 'Title',
                    errorText: problems.contains(TaskProblem.missingTitle)
                        ? TaskProblem.missingTitle.message
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: staff.contains(assignee) ? assignee : null,
                  decoration: InputDecoration(
                    labelText: 'Assignee',
                    errorText: problems.contains(TaskProblem.missingAssignee)
                        ? TaskProblem.missingAssignee.message
                        : null,
                  ),
                  items: [
                    for (final s in staff)
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => assignee = value ?? assignee),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<TaskPriority>(
                  initialValue: priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: [
                    for (final p in TaskPriority.values)
                      DropdownMenuItem(value: p, child: Text(p.label)),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => priority = value ?? priority),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text('Due: ${_formatDate(due)}'),
                    ),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: due,
                          firstDate: DateTime(2026),
                          lastDate: DateTime(2028, 12, 31),
                        );
                        if (picked != null) {
                          setDialogState(() => due = picked);
                        }
                      },
                      child: const Text('Change'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                // FR6 exception: missing title or due date rejects creation.
                final found = Task.validate(
                  title: title.text,
                  due: due,
                  assignee: assignee,
                );
                if (found.isNotEmpty) {
                  setDialogState(() => problems = found);
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved ?? false) {
      final task = Task(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title.text.trim(),
        assignee: assignee,
        due: due,
        priority: priority,
        description:
            description.text.trim().isEmpty ? null : description.text.trim(),
      );
      try {
        await _repo.save(task);
        _reload();
        _say('Task created');
      } on TaskRepositoryException catch (e) {
        _say(e.message);
      }
    }

    title.dispose();
    description.dispose();
  }

  static String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      bottomNavigationBar: const AppNav(current: 2),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTask,
        child: const Icon(Icons.add),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: FutureBuilder<List<Task>>(
            future: _tasks,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _message(
                  'Could not load tasks. Check your connection and try again.',
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final all = snapshot.data!;
              final tasks = _filter == null
                  ? [...all]
                  : all.where((t) => t.status == _filter).toList();

              // FR6 criterion 3: overdue unfinished tasks come first.
              tasks.sort((a, b) {
                final ao = a.isOverdueOn(today);
                final bo = b.isOverdueOn(today);
                if (ao != bo) return ao ? -1 : 1;
                return a.due.compareTo(b.due);
              });

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _filter == null,
                        onSelected: (_) => setState(() => _filter = null),
                      ),
                      for (final s in TaskStatus.values)
                        ChoiceChip(
                          label: Text(s.label),
                          selected: _filter == s,
                          onSelected: (_) => setState(() => _filter = s),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (all.isEmpty)
                    _message('No tasks yet. Tap + to create one.')
                  else if (tasks.isEmpty)
                    _message('No tasks with this status.')
                  else
                    for (final task in tasks)
                      _TaskCard(
                        task: task,
                        today: today,
                        onStatus: (s) => _setStatus(task, s),
                      ),
                  const SizedBox(height: 8),
                  Text(
                    'Overdue first. Tasks that are not Done appear in the '
                    'handover (FR7).',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 60),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _message(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text(text, textAlign: TextAlign.center)),
      );
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.today,
    required this.onStatus,
  });

  final Task task;
  final DateTime today;
  final ValueChanged<TaskStatus> onStatus;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final overdue = task.isOverdueOn(today);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(task.title),
        subtitle: Text(
          '${task.assignee} - ${task.priority.label} - due '
          '${_TasksScreenState._formatDate(task.due)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (overdue)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                // Text and icon, not colour alone (NFR-SUS-02).
                child: Chip(
                  avatar: Icon(
                    Icons.warning_amber,
                    size: 14,
                    color: colors.onErrorContainer,
                  ),
                  label: const Text(
                    'Overdue',
                    style: TextStyle(fontSize: 11),
                  ),
                  backgroundColor: colors.errorContainer,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            PopupMenuButton<TaskStatus>(
              initialValue: task.status,
              onSelected: onStatus,
              itemBuilder: (context) => [
                for (final s in TaskStatus.values)
                  PopupMenuItem(value: s, child: Text(s.label)),
              ],
              child: Chip(
                label: Text(
                  task.statusLabel,
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
