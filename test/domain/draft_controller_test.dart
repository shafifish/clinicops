import 'package:clinicops/domain/ai/ai_draft.dart';
import 'package:clinicops/domain/ai/ai_quota.dart';
import 'package:clinicops/domain/ai/draft_controller.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_ai_service.dart';

const okReply = 'Stock: Loratadine 10mg expected 20, counted 22.';
final stock = [
  {'medicine': 'Loratadine 10mg', 'expected': 20, 'counted': 22}
];

DraftController make(FakeAiService ai,
    {AiQuota? quota, Duration timeout = const Duration(seconds: 30)}) {
  var n = 0;
  return DraftController(
    service: ai,
    quota: quota ?? AiQuota(),
    userId: 'siti',
    newId: () => 'd${++n}',
    today: () => DateTime(2026, 11, 14),
    timeout: timeout,
  );
}

Future<DraftResult> ask(DraftController c, {List<Map<String, Object?>>? s}) =>
    c.requestDraft(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: s ?? stock,
    );

void main() {
  test('FR11 valid reply gives a draft and the AI is called once', () async {
    final ai = FakeAiService(okReply);
    final r = await ask(make(ai));
    expect(r.outcome, DraftOutcome.created);
    expect(r.draft!.text, okReply);
    expect(ai.calls, 1);
  });

  test('FR11 no records -> no AI request and no quota used', () async {
    final ai = FakeAiService(okReply);
    final quota = AiQuota();
    final r = await ask(make(ai, quota: quota), s: const []);
    expect(r.outcome, DraftOutcome.noRecords);
    expect(ai.calls, 0);
    expect(quota.used('siti', DateTime(2026, 11, 14)), 0);
  });

  test('NFR13 limit reached -> no AI request', () async {
    final ai = FakeAiService(okReply);
    final r = await ask(make(ai, quota: AiQuota(seed: {'siti|2026-11-14': 20})));
    expect(r.outcome, DraftOutcome.limitReached);
    expect(ai.calls, 0);
  });

  test('FR11 AC2 service failure creates no draft', () async {
    final ai = FakeAiService(okReply)..error = Exception('offline');
    final c = make(ai);
    final r = await ask(c);
    expect(r.outcome, DraftOutcome.serviceFailed);
    expect(r.draft, isNull);
    expect(c.current, isNull);
  });

  test('NFR11 timeout creates no draft', () async {
    final ai = FakeAiService(okReply)..delay = const Duration(milliseconds: 200);
    final r = await ask(make(ai, timeout: const Duration(milliseconds: 20)));
    expect(r.outcome, DraftOutcome.serviceFailed);
  });

  test('invalid reply is rejected and not kept', () async {
    final ai = FakeAiService('');
    final c = make(ai);
    final r = await ask(c);
    expect(r.outcome, DraftOutcome.invalidReply);
    expect(c.current, isNull);
  });

  test('only successful drafts use the daily limit: failures are given back',
      () async {
    final day = DateTime(2026, 11, 14);
    final quota = AiQuota();

    final failing = FakeAiService(okReply)..error = Exception('offline');
    await ask(make(failing, quota: quota));
    expect(quota.used('siti', day), 0);

    final slow = FakeAiService(okReply)..delay = const Duration(milliseconds: 200);
    await ask(make(slow, quota: quota, timeout: const Duration(milliseconds: 20)));
    expect(quota.used('siti', day), 0);

    await ask(make(FakeAiService(''), quota: quota));
    expect(quota.used('siti', day), 0);

    await ask(make(FakeAiService(okReply), quota: quota));
    expect(quota.used('siti', day), 1);
  });

  test('payload sent to the service has no extra fields (NFR12)', () async {
    final ai = FakeAiService(okReply);
    await ask(make(ai), s: [
      {'medicine': 'Loratadine 10mg', 'expected': 20, 'counted': 22, 'author': 'Siti'}
    ]);
    expect(ai.lastPayload!.toJson().toString().contains('Siti'), isFalse);
  });
}
