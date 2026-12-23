
import 'package:material_ui/material_ui.dart';

import '../app_routes.dart';
import '../app_services.dart';
import '../domain/activity/activity.dart';
import '../domain/activity/activity_repository.dart';
import '../domain/task/task.dart';
// Activity and Task are hidden: this screen uses the domain models.
// Only AppData is still needed from the prototype data (issue #35).
import '../data.dart' hide Activity, Task;
import '../services/auth_service.dart';
import '../widgets/app_nav.dart';

/// UI-02 Dashboard (FR5 daily activity, FR6 task summary).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  /// FR6 summary. Loaded once; the Tasks screen owns editing.
  late final Future<List<Task>> _tasks =
      AppServices.instance.tasks.listTasks();

  /// FR5. Today's activities, reloaded after each save.
  List<Activity> _today = const [];

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  static String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _loadActivities() async {
    try {
      final found = await AppServices.instance.activities
          .listForDay(DateTime.now());
      if (!mounted) return;
      setState(() => _today = found);
    } on ActivityRepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _signOut() async {
    try {
      await AuthService().signOut();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.login,
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to sign out. Try again.'),
        ),
      );
    }
  }

  Future<void> _addActivity() async {
    const typeOptions = activityTypes;
    var type = typeOptions.first;
    final description = TextEditingController();
    var showError = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add activity'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: [
                      for (final t in typeOptions)
                        DropdownMenuItem(value: t, child: Text(t)),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => type = value ?? type),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: description,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Description',
                      errorText: showError ? 'Description is required' : null,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    // FR5 exception: a blank description is rejected.
                    final problems = Activity.validate(
                      type: type,
                      description: description.text,
                    );
                    if (problems.isNotEmpty) {
                      setDialogState(() => showError = true);
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved ?? false) {
      final now = TimeOfDay.now();
      final stamp =
          '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}';

      final saveTime = DateTime.now();
      try {
        await AppServices.instance.activities.add(
          Activity(
            id: saveTime.microsecondsSinceEpoch.toString(),
            date: DateTime(saveTime.year, saveTime.month, saveTime.day),
            type: type,
            description: description.text.trim(),
            author: AppServices.instance.approverName,
            recordedAt: saveTime,
            time: stamp,
          ),
        );
        await _loadActivities();
        if (!mounted) {
          description.dispose();
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Activity saved')),
        );
      } on ActivityRepositoryException catch (e) {
        if (!mounted) {
          description.dispose();
          return;
        }
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }

    description.dispose();
  }

  void _showAllDates() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            'All activity by date',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          ListTile(
            dense: true,
            leading: const Icon(Icons.calendar_today, size: 18),
            title: Text(_formatDate(DateTime.now())),
            subtitle: Text(
              _today.length == 1 ? '1 entry' : '${_today.length} entries',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Earlier dates are not browsable yet. Activities are stored by '
            'date and already reach reports for their date (FR5, FR8).',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      bottomNavigationBar: const AppNav(current: 0),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Good morning, ${AppData.currentUser}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _SummaryTile(
                      value: '${AppData.unresolvedDiscrepancies}',
                      label: 'Unresolved\ndiscrepancies',
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.stock),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FutureBuilder<List<Task>>(
                      future: _tasks,
                      builder: (context, snapshot) {
                        final tasks = snapshot.data ?? const <Task>[];
                        final today = DateTime.now();
                        final open =
                            tasks.where((t) => t.isUnfinished).length;
                        final overdue =
                            tasks.where((t) => t.isOverdueOn(today)).length;
                        return _SummaryTile(
                          value: snapshot.hasData ? '$open' : '-',
                          label: snapshot.hasData
                              ? '$overdue overdue'
                              : 'loading',
                          heading: 'Open tasks',
                          onTap: () =>
                              Navigator.pushNamed(context, AppRoutes.tasks),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Today's activity",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton(
                    onPressed: _showAllDates,
                    child: const Text('View all'),
                  ),
                ],
              ),
              if (_today.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('Nothing recorded today yet.'),
                ),
              for (final activity in _today)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${activity.time ?? ''}  ${activity.type}'.trim(),
                    ),
                    subtitle: Text(activity.description),
                    trailing: Text(
                      activity.author,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _addActivity,
                      icon: const Icon(Icons.add),
                      label: const Text('Add activity'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.handover),
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Handover'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Activities recorded here feed report generation (FR8) and '
                'AI drafting (FR11).',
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

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.value,
    required this.label,
    required this.onTap,
    this.heading,
  });

  final String value;
  final String label;
  final String? heading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: colors.primary,
                ),
              ),
              if (heading != null)
                Text(
                  heading!,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              Text(
                label,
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
