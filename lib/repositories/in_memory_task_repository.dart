import '../domain/task/task.dart';
import '../domain/task/task_repository.dart';

/// Stand-in until Firestore is wired in. Also used by tests.
class InMemoryTaskRepository implements TaskRepository {
  InMemoryTaskRepository([Iterable<Task> initial = const []]) {
    for (final t in initial) {
      _byId[t.id] = t;
    }
  }

  final Map<String, Task> _byId = {};

  /// Tests set these to simulate failures.
  bool failNextList = false;
  bool failNextSave = false;
  int saveCalls = 0;

  @override
  Future<List<Task>> listTasks() async {
    if (failNextList) {
      failNextList = false;
      throw TaskRepositoryException('Could not load tasks');
    }
    return _byId.values.toList();
  }

  @override
  Future<void> save(Task task) async {
    saveCalls++;
    if (failNextSave) {
      failNextSave = false;
      throw TaskRepositoryException('Could not save task');
    }
    _byId[task.id] = task; // same id overwrites, never duplicates
  }

  @override
  Future<void> updateStatus(String id, TaskStatus status) async {
    final existing = _byId[id];
    if (existing == null) {
      throw TaskRepositoryException('No task with id $id');
    }
    _byId[id] = existing.copyWith(status: status);
  }
}
