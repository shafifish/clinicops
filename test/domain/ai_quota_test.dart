import 'package:clinicops/domain/ai/ai_quota.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 11, 14);

  // UT-25
  test('UT-25 20th request allowed, 21st rejected, counter stays at 20', () {
    final q = AiQuota(seed: {'siti|2026-11-14': 19});
    expect(q.tryConsume('siti', day), isTrue); // 20th
    expect(q.used('siti', day), 20);
    expect(q.tryConsume('siti', day), isFalse); // 21st
    expect(q.used('siti', day), 20);
  });

  test('a seeded counter above the limit is clamped to 20', () {
    final q = AiQuota(seed: {'siti|2026-11-14': 21});
    expect(q.used('siti', day), 20);
    expect(q.canRequest('siti', day), isFalse);
  });

  test('release gives a request back and never goes below zero', () {
    final q = AiQuota(seed: {'siti|2026-11-14': 1});
    q.release('siti', day);
    expect(q.used('siti', day), 0);
    q.release('siti', day);
    expect(q.used('siti', day), 0);
  });

  test('limit is per user and per day', () {
    final q = AiQuota(seed: {'siti|2026-11-14': 20});
    expect(q.canRequest('aminah', day), isTrue);
    expect(q.canRequest('siti', DateTime(2026, 11, 15)), isTrue);
  });
}
