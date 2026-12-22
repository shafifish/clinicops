import 'package:clinicops/domain/activity/activity.dart';
import 'package:clinicops/domain/activity/activity_repository.dart';
import 'package:clinicops/repositories/in_memory_activity_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Activity act(String id, DateTime date, {DateTime? recordedAt}) => Activity(
      id: id,
      date: date,
      type: 'Delivery',
      description: 'Boxes checked',
      author: 'Siti',
      recordedAt: recordedAt ?? date,
    );

void main() {
  group('listForDay', () {
    test('returns only the activities recorded on that day', () async {
      final repo = InMemoryActivityRepository([
        act('a', DateTime(2026, 12, 22)),
        act('b', DateTime(2026, 12, 23)),
        act('c', DateTime(2026, 12, 23, 16)),
      ]);
      final found = await repo.listForDay(DateTime(2026, 12, 23));
      expect(found, hasLength(2));
      expect(found.map((a) => a.id), containsAll(<String>['b', 'c']));
    });

    test('ignores the time of day on the day asked for', () async {
      final repo = InMemoryActivityRepository([
        act('a', DateTime(2026, 12, 23, 9)),
      ]);
      final found = await repo.listForDay(DateTime(2026, 12, 23, 23, 59));
      expect(found, hasLength(1));
    });

    test('newest recording first', () async {
      final repo = InMemoryActivityRepository([
        act('early', DateTime(2026, 12, 23),
            recordedAt: DateTime(2026, 12, 23, 9)),
        act('late', DateTime(2026, 12, 23),
            recordedAt: DateTime(2026, 12, 23, 17)),
      ]);
      final found = await repo.listForDay(DateTime(2026, 12, 23));
      expect(found.first.id, 'late');
    });

    test('a day with nothing recorded returns empty, not an error', () async {
      final repo = InMemoryActivityRepository();
      expect(await repo.listForDay(DateTime(2026, 12, 23)), isEmpty);
    });
  });

  group('add', () {
    test('a saved activity comes back on its own day', () async {
      final repo = InMemoryActivityRepository();
      await repo.add(act('a', DateTime(2026, 12, 23)));
      expect(await repo.listForDay(DateTime(2026, 12, 23)), hasLength(1));
      expect(repo.addCalls, 1);
    });

    test('the same id overwrites instead of duplicating', () async {
      final repo = InMemoryActivityRepository();
      final first = act('a', DateTime(2026, 12, 23));
      await repo.add(first);
      await repo.add(first.copyWith(description: 'Updated'));
      final found = await repo.listForDay(DateTime(2026, 12, 23));
      expect(found, hasLength(1));
      expect(found.single.description, 'Updated');
    });
  });

  group('failure flags', () {
    test('failNextList throws once, then recovers', () async {
      final repo = InMemoryActivityRepository()..failNextList = true;
      await expectLater(
        repo.listForDay(DateTime(2026, 12, 23)),
        throwsA(isA<ActivityRepositoryException>()),
      );
      expect(await repo.listForDay(DateTime(2026, 12, 23)), isEmpty);
    });

    test('failNextAdd throws and the activity is not saved', () async {
      final repo = InMemoryActivityRepository()..failNextAdd = true;
      await expectLater(
        repo.add(act('a', DateTime(2026, 12, 23))),
        throwsA(isA<ActivityRepositoryException>()),
      );
      expect(await repo.listForDay(DateTime(2026, 12, 23)), isEmpty);
      expect(repo.addCalls, 1, reason: 'a failed attempt still counts');
    });
  });
}
