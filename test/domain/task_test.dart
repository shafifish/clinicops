import 'package:clinicops/domain/ai/ai_payload_builder.dart';
import 'package:clinicops/domain/task/task.dart';
import 'package:flutter_test/flutter_test.dart';

final today = DateTime(2026, 12, 23);

Task sample({
  DateTime? due,
  TaskStatus status = TaskStatus.pending,
  TaskPriority priority = TaskPriority.high,
}) =>
    Task(
      id: 't1',
      title: 'Recount amoxicillin',
      assignee: 'Aminah',
      due: due ?? DateTime(2026, 12, 24),
      priority: priority,
      status: status,
    );

void main() {
  group('validation (FR6)', () {
    test('a complete task has no problems', () {
      expect(
        Task.validate(title: 'Recount', due: today, assignee: 'Aminah'),
        isEmpty,
      );
    });

    test('a missing title is rejected', () {
      expect(
        Task.validate(title: '  ', due: today, assignee: 'Aminah'),
        contains(TaskProblem.missingTitle),
      );
    });

    test('a missing due date is rejected', () {
      expect(
        Task.validate(title: 'Recount', due: null, assignee: 'Aminah'),
        contains(TaskProblem.missingDueDate),
      );
    });

    test('a missing assignee is rejected', () {
      expect(
        Task.validate(title: 'Recount', due: today, assignee: ''),
        contains(TaskProblem.missingAssignee),
      );
    });

    test('every problem has a message', () {
      for (final p in TaskProblem.values) {
        expect(p.message, isNotEmpty);
      }
    });
  });

  group('overdue (FR6 criterion 3)', () {
    test('due yesterday and unfinished is overdue', () {
      expect(sample(due: DateTime(2026, 12, 22)).isOverdueOn(today), isTrue);
    });

    test('due today is not overdue', () {
      expect(sample(due: today).isOverdueOn(today), isFalse);
    });

    test('a later time on the due day is still not overdue', () {
      final t = sample(due: DateTime(2026, 12, 23, 8, 0));
      expect(t.isOverdueOn(DateTime(2026, 12, 23, 23, 59)), isFalse);
    });

    test('due tomorrow is not overdue', () {
      expect(sample(due: DateTime(2026, 12, 24)).isOverdueOn(today), isFalse);
    });

    test('a done task is never overdue', () {
      final t = sample(due: DateTime(2026, 1, 1), status: TaskStatus.done);
      expect(t.isOverdueOn(today), isFalse);
    });
  });

  group('unfinished', () {
    test('pending and in progress are unfinished, done is not', () {
      expect(sample(status: TaskStatus.pending).isUnfinished, isTrue);
      expect(sample(status: TaskStatus.inProgress).isUnfinished, isTrue);
      expect(sample(status: TaskStatus.done).isUnfinished, isFalse);
    });

    test('unfinishedFirstByDue drops done and sorts soonest first', () {
      final tasks = [
        sample(due: DateTime(2026, 12, 30)),
        sample(due: DateTime(2026, 12, 20), status: TaskStatus.done),
        sample(due: DateTime(2026, 12, 25)),
      ];
      final open = unfinishedFirstByDue(tasks);
      expect(open, hasLength(2));
      expect(open.first.due, DateTime(2026, 12, 25));
    });
  });

  group('labels', () {
    test('match the SRS wording', () {
      expect(TaskPriority.low.label, 'Low');
      expect(TaskPriority.medium.label, 'Medium');
      expect(TaskPriority.high.label, 'High');
      expect(TaskStatus.pending.label, 'Pending');
      expect(TaskStatus.inProgress.label, 'In Progress');
      expect(TaskStatus.done.label, 'Done');
    });
  });

  group('AI row (NFR12)', () {
    test('only uses keys the payload builder allows', () {
      final row = sample().toAiRow();
      expect(row.keys.every(AiPayloadBuilder.taskKeys.contains), isTrue);
    });

    test('never leaks the assignee', () {
      final row = sample().toAiRow();
      expect(row.containsKey('assignee'), isFalse);
      expect(row.values.join(), isNot(contains('Aminah')));
    });

    test('sends the status and priority as the SRS labels', () {
      final row = sample(status: TaskStatus.inProgress).toAiRow();
      expect(row['status'], 'In Progress');
      expect(row['priority'], 'High');
    });
  });

  group('isOverdue, the screen-facing version (FR7)', () {
    test('an unfinished task due a week ago is overdue now', () {
      final t = sample(due: DateTime.now().subtract(const Duration(days: 7)));
      expect(t.isOverdue, isTrue);
    });

    test('a done task is never overdue, whatever the date', () {
      final t = sample(
        due: DateTime.now().subtract(const Duration(days: 7)),
        status: TaskStatus.done,
      );
      expect(t.isOverdue, isFalse);
    });

    test('a task due next week is not overdue', () {
      final t = sample(due: DateTime.now().add(const Duration(days: 7)));
      expect(t.isOverdue, isFalse);
    });

    test('it agrees with isOverdueOn for today', () {
      final t = sample(due: DateTime.now().subtract(const Duration(days: 2)));
      expect(t.isOverdue, t.isOverdueOn(DateTime.now()));
    });
  });

  group('statusLabel', () {
    test('prints what the handover screen would show', () {
      expect(sample(status: TaskStatus.inProgress).statusLabel, 'In Progress');
      expect(sample(status: TaskStatus.done).statusLabel, 'Done');
    });
  });

  group('copyWith', () {
    test('changes the status and keeps everything else', () {
      final changed = sample().copyWith(status: TaskStatus.done);
      expect(changed.status, TaskStatus.done);
      expect(changed.title, 'Recount amoxicillin');
      expect(changed.assignee, 'Aminah');
    });
  });
}
