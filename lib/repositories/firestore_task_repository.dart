import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/task/task.dart';
import '../domain/task/task_repository.dart';

/// FR6 task storage on Firestore.
///
/// Field names follow the SDS data dictionary: title, description,
/// assignedTo, dueDate, priority, status, createdBy, createdDate.
/// Priority and status are stored as the enum names (low/medium/high,
/// pending/inProgress/done), not the display labels, so a wording change in
/// the UI never breaks stored data.
class FirestoreTaskRepository implements TaskRepository {
  FirestoreTaskRepository({
    FirebaseFirestore? firestore,
    required String Function() currentUserId,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _uid = currentUserId;

  final FirebaseFirestore _db;
  final String Function() _uid;

  CollectionReference<Map<String, dynamic>> get _tasks =>
      _db.collection('tasks');

  @override
  Future<List<Task>> listTasks() async {
    try {
      final snap = await _tasks.get();
      return snap.docs.map((d) => taskFromMap(d.id, d.data())).toList();
    } on Exception catch (e) {
      throw TaskRepositoryException('Could not load tasks: $e');
    }
  }

  /// Live list, so a status change on one device shows on another.
  Stream<List<Task>> watchTasks() {
    return _tasks.snapshots().map(
          (snap) => snap.docs.map((d) => taskFromMap(d.id, d.data())).toList(),
        );
  }

  @override
  Future<void> save(Task task) async {
    try {
      await _tasks.doc(task.id).set({
        ...taskToMap(task),
        'createdBy': _uid(),
        'createdDate': FieldValue.serverTimestamp(),
      });
    } on Exception catch (e) {
      throw TaskRepositoryException('Could not save the task: $e');
    }
  }

  @override
  Future<void> updateStatus(String id, TaskStatus status) async {
    try {
      await _tasks.doc(id).update({'status': status.name});
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') {
        throw TaskRepositoryException('No task with id $id');
      }
      throw TaskRepositoryException('Could not update the task: $e');
    }
  }
}

/// Mapping kept as plain functions on a Map so it can be tested without a
/// Firestore instance.
Task taskFromMap(String id, Map<String, Object?> data) {
  return Task(
    id: id,
    title: (data['title'] as String?) ?? '',
    assignee: (data['assignedTo'] as String?) ?? '',
    due: taskDateFromValue(data['dueDate']),
    priority: priorityFromName(data['priority'] as String?),
    status: statusFromName(data['status'] as String?),
    description: data['description'] as String?,
  );
}

Map<String, Object?> taskToMap(Task task) {
  return {
    'title': task.title,
    'description': task.description,
    'assignedTo': task.assignee,
    'dueDate': Timestamp.fromDate(task.due),
    'priority': task.priority.name,
    'status': task.status.name,
  };
}

/// An unknown or missing value falls back rather than throwing, so one bad
/// document cannot blank the whole list.
TaskPriority priorityFromName(String? name) {
  return TaskPriority.values.firstWhere(
    (p) => p.name == name,
    orElse: () => TaskPriority.medium,
  );
}

TaskStatus statusFromName(String? name) {
  return TaskStatus.values.firstWhere(
    (s) => s.name == name,
    orElse: () => TaskStatus.pending,
  );
}

DateTime taskDateFromValue(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
