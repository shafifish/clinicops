import 'package:clinicops/domain/task/task.dart';
import 'package:clinicops/repositories/firestore_task_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('reading a task document', () {
    test('reads every field', () {
      final t = taskFromMap('t1', {
        'title': 'Recount amoxicillin',
        'description': 'Aisle 2',
        'assignedTo': 'Aminah',
        'dueDate': DateTime(2026, 12, 29),
        'priority': 'high',
        'status': 'inProgress',
      });
      expect(t.id, 't1');
      expect(t.title, 'Recount amoxicillin');
      expect(t.description, 'Aisle 2');
      expect(t.assignee, 'Aminah');
      expect(t.due, DateTime(2026, 12, 29));
      expect(t.priority, TaskPriority.high);
      expect(t.status, TaskStatus.inProgress);
      expect(t.statusLabel, 'In Progress');
    });

    test('a document missing fields does not crash the list', () {
      final t = taskFromMap('t2', const {});
      expect(t.title, '');
      expect(t.assignee, '');
      expect(t.priority, TaskPriority.medium);
      expect(t.status, TaskStatus.pending);
    });

    test('an unknown priority or status falls back instead of throwing', () {
      expect(priorityFromName('urgent'), TaskPriority.medium);
      expect(statusFromName('Blocked'), TaskStatus.pending);
      expect(priorityFromName(null), TaskPriority.medium);
    });

    test('a Firestore timestamp is converted', () {
      final ts = Timestamp.fromDate(DateTime(2026, 12, 29, 9));
      expect(taskDateFromValue(ts), DateTime(2026, 12, 29, 9));
    });

    test('a pending server timestamp falls back', () {
      expect(taskDateFromValue(null), DateTime.fromMillisecondsSinceEpoch(0));
    });
  });

  group('writing a task document', () {
    final task = Task(
      id: 't1',
      title: 'Recount amoxicillin',
      assignee: 'Aminah',
      due: DateTime(2026, 12, 29),
      priority: TaskPriority.low,
      status: TaskStatus.done,
      description: 'Aisle 2',
    );

    test('uses the SDS field names', () {
      final m = taskToMap(task);
      expect(
        m.keys.toSet(),
        {'title', 'description', 'assignedTo', 'dueDate', 'priority', 'status'},
      );
    });

    test('stores enum names, not display labels', () {
      final m = taskToMap(task);
      expect(m['priority'], 'low');
      expect(m['status'], 'done');
      expect(m['priority'], isNot('Low'),
          reason: 'a UI wording change must not break stored data');
    });

    test('a task survives a write then a read unchanged', () {
      final m = taskToMap(task);
      final back = taskFromMap('t1', m);
      expect(back.title, task.title);
      expect(back.assignee, task.assignee);
      expect(back.priority, task.priority);
      expect(back.status, task.status);
      expect(back.description, task.description);
      expect(back.due, task.due);
    });
  });
}
