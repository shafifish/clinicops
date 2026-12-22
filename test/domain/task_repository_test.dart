import 'package:clinicops/domain/task/task.dart';
import 'package:clinicops/domain/task/task_repository.dart';
import 'package:clinicops/repositories/in_memory_task_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Task tsk(String id, {TaskStatus status = TaskStatus.pending}) => Task(
      id: id,
      title: 'Recount $id',
      assignee: 'Aminah',
      due: DateTime(2026, 12, 24),
      priority: TaskPriority.medium,
      status: status,
    );

void main() {
  group('listTasks', () {
    test('returns everything it was seeded with', () async {
      final repo = InMemoryTaskRepository([tsk('a'), tsk('b')]);
      expect(await repo.listTasks(), hasLength(2));
    });

    test('an empty repository returns empty, not an error', () async {
      expect(await InMemoryTaskRepository().listTasks(), isEmpty);
    });
  });

  group('save', () {
    test('a saved task comes back', () async {
      final repo = InMemoryTaskRepository();
      await repo.save(tsk('a'));
      expect(await repo.listTasks(), hasLength(1));
      expect(repo.saveCalls, 1);
    });

    test('the same id overwrites instead of duplicating', () async {
      final repo = InMemoryTaskRepository();
      await repo.save(tsk('a'));
      await repo.save(tsk('a').copyWith(title: 'Renamed'));
      final tasks = await repo.listTasks();
      expect(tasks, hasLength(1));
      expect(tasks.single.title, 'Renamed');
    });
  });

  group('updateStatus (FR6 criterion 2)', () {
    test('changes the status and keeps the rest', () async {
      final repo = InMemoryTaskRepository([tsk('a')]);
      await repo.updateStatus('a', TaskStatus.done);
      final task = (await repo.listTasks()).single;
      expect(task.status, TaskStatus.done);
      expect(task.title, 'Recount a');
      expect(task.assignee, 'Aminah');
    });

    test('an unknown id throws rather than silently doing nothing', () {
      final repo = InMemoryTaskRepository();
      expect(
        () => repo.updateStatus('nope', TaskStatus.done),
        throwsA(isA<TaskRepositoryException>()),
      );
    });

    test('marking done stops the task being unfinished', () async {
      final repo = InMemoryTaskRepository([tsk('a')]);
      await repo.updateStatus('a', TaskStatus.done);
      expect((await repo.listTasks()).single.isUnfinished, isFalse);
    });
  });

  group('failure flags', () {
    test('failNextList throws once, then recovers', () async {
      final repo = InMemoryTaskRepository()..failNextList = true;
      await expectLater(
        repo.listTasks(),
        throwsA(isA<TaskRepositoryException>()),
      );
      expect(await repo.listTasks(), isEmpty);
    });

    test('failNextSave throws and the task is not saved', () async {
      final repo = InMemoryTaskRepository()..failNextSave = true;
      await expectLater(
        repo.save(tsk('a')),
        throwsA(isA<TaskRepositoryException>()),
      );
      expect(await repo.listTasks(), isEmpty);
      expect(repo.saveCalls, 1, reason: 'a failed attempt still counts');
    });
  });
}
