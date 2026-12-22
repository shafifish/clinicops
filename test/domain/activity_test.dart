import 'package:clinicops/domain/activity/activity.dart';
import 'package:clinicops/domain/ai/ai_payload_builder.dart';
import 'package:flutter_test/flutter_test.dart';

Activity sample({String? time, String? notes}) => Activity(
      id: 'a1',
      date: DateTime(2026, 12, 23, 14, 30),
      type: 'Delivery',
      description: 'Boxes checked and shelved',
      author: 'Siti',
      recordedAt: DateTime(2026, 12, 23, 14, 35),
      time: time,
      notes: notes,
    );

void main() {
  group('validation (FR5)', () {
    test('a complete activity has no problems', () {
      expect(
        Activity.validate(type: 'Delivery', description: 'Boxes checked'),
        isEmpty,
      );
    });

    test('a blank description is rejected', () {
      expect(
        Activity.validate(type: 'Delivery', description: '   '),
        contains(ActivityProblem.missingDescription),
      );
    });

    test('a blank type is rejected', () {
      expect(
        Activity.validate(type: '', description: 'Boxes checked'),
        contains(ActivityProblem.missingType),
      );
    });

    test('both blank gives both problems', () {
      expect(Activity.validate(type: '', description: ''), hasLength(2));
    });

    test('every problem has a message', () {
      for (final p in ActivityProblem.values) {
        expect(p.message, isNotEmpty);
      }
    });
  });

  group('day', () {
    test('drops the time of day', () {
      expect(sample().day, DateTime(2026, 12, 23));
    });
  });

  group('AI row (NFR12)', () {
    test('only uses keys the payload builder allows', () {
      final row = sample(time: '09:15').toAiRow();
      expect(
        row.keys.every(AiPayloadBuilder.activityKeys.contains),
        isTrue,
        reason: 'a key not on the allow-list is dropped silently',
      );
    });

    test('never leaks the author or notes', () {
      final row = sample(notes: 'spoke to the supplier').toAiRow();
      expect(row.containsKey('author'), isFalse);
      expect(row.containsKey('notes'), isFalse);
      expect(row.values.join(), isNot(contains('Siti')));
    });

    test('leaves time out when it was not recorded', () {
      expect(sample().toAiRow().containsKey('time'), isFalse);
    });

    test('includes time when it was recorded', () {
      expect(sample(time: '09:15').toAiRow()['time'], '09:15');
    });
  });

  group('copyWith', () {
    test('changes the description and keeps everything else', () {
      final changed = sample().copyWith(description: 'Updated');
      expect(changed.description, 'Updated');
      expect(changed.id, 'a1');
      expect(changed.author, 'Siti');
    });
  });
}
