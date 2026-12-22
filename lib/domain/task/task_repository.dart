import 'task.dart';

class TaskRepositoryException implements Exception {
  TaskRepositoryException(this.message);
  final String message;
  @override
  String toString() => 'TaskRepositoryException: $message';
}

/// The app depends on this interface only. A Firestore version comes later.
abstract class TaskRepository {
  /// Every task. Throws [TaskRepositoryException] on failure.
  Future<List<Task>> listTasks();

  /// Creates or replaces one task. Throws [TaskRepositoryException] on
  /// failure.
  Future<void> save(Task task);

  /// Changes only the status of an existing task (FR6 acceptance criterion
  /// 2). Throws [TaskRepositoryException] if the task is unknown.
  Future<void> updateStatus(String id, TaskStatus status);
}
