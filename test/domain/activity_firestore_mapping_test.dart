import 'package:clinicops/domain/activity/activity.dart';
import 'package:clinicops/repositories/firestore_activity_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('activity types (FR5)', () {
    test('the list is not empty and has no blanks', () {
      expect(activityTypes, isNotEmpty);
      expect(activityTypes.any((t) => t.trim().isEmpty), isFalse);
    });

    test('every type passes validation', () {
      for (final t in activityTypes) {
        expect(Activity.validate(type: t, description: 'Something happened'),
            isEmpty);
      }
    });
  });

  group('reading an activity document', () {
    test('reads every field', () {
      final a = activityFromMap('a1', {
        'activityDate': DateTime(2026, 12, 23),
        'activityType': 'Delivery',
        'activityDescription': 'Boxes checked and shelved',
        'author': 'Siti',
        'recordedAt': DateTime(2026, 12, 23, 9, 15),
        'time': '09:15',
        'notes': 'Two cartons short',
      });
      expect(a.id, 'a1');
      expect(a.type, 'Delivery');
      expect(a.description, 'Boxes checked and shelved');
      expect(a.author, 'Siti');
      expect(a.time, '09:15');
      expect(a.notes, 'Two cartons short');
      expect(a.day, DateTime(2026, 12, 23));
    });

    test('a document missing optional fields still loads', () {
      final a = activityFromMap('a2', {
        'activityDate': DateTime(2026, 12, 23),
        'activityType': 'Note',
        'activityDescription': 'Quiet morning',
        'author': 'Hafiz',
        'recordedAt': DateTime(2026, 12, 23, 8),
      });
      expect(a.time, isNull);
      expect(a.notes, isNull);
    });

    test('a document missing everything does not crash the list', () {
      final a = activityFromMap('a3', const {});
      expect(a.type, '');
      expect(a.description, '');
      expect(a.author, '');
    });

    test('a Firestore timestamp is converted', () {
      final ts = Timestamp.fromDate(DateTime(2026, 12, 23, 9, 15));
      expect(activityDateFromValue(ts), DateTime(2026, 12, 23, 9, 15));
    });

    test('a pending server timestamp falls back', () {
      expect(
        activityDateFromValue(null),
        DateTime.fromMillisecondsSinceEpoch(0),
      );
    });
  });

  group('writing an activity document', () {
    final activity = Activity(
      id: 'a1',
      date: DateTime(2026, 12, 23),
      type: 'Delivery',
      description: 'Boxes checked',
      author: 'Siti',
      recordedAt: DateTime(2026, 12, 23, 9, 15),
      time: '09:15',
    );

    test('uses the SDS field names', () {
      expect(
        activityToMap(activity).keys.toSet(),
        {
          'activityDate',
          'activityType',
          'activityDescription',
          'author',
          'time',
          'notes',
        },
      );
    });

    test('an activity survives a write then a read unchanged', () {
      final m = activityToMap(activity);
      final back = activityFromMap('a1', m);
      expect(back.type, activity.type);
      expect(back.description, activity.description);
      expect(back.author, activity.author);
      expect(back.time, activity.time);
      expect(back.day, activity.day);
    });

    test('the author is stored but never reaches the AI payload (NFR12)', () {
      expect(activityToMap(activity)['author'], 'Siti');
      expect(activity.toAiRow().containsKey('author'), isFalse);
      expect(activity.toAiRow().values.join(), isNot(contains('Siti')));
    });
  });
}
