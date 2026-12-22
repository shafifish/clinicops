import 'package:clinicops/domain/ai/ai_draft.dart';
import 'package:clinicops/domain/ai/ai_quota.dart';
import 'package:clinicops/domain/ai/draft_controller.dart';
import 'package:clinicops/domain/report/approval_service.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:clinicops/repositories/in_memory_report_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_ai_service.dart';

final draft = AiDraft(
  id: 'd1',
  kind: ReportKind.daily,
  date: DateTime(2026, 11, 14),
  language: AiLanguage.english,
  text: 'AI text',
);
final now = DateTime(2026, 11, 14, 17, 30);

Future<ApprovalResult> approve(
  ApprovalService s, {
  String text = 'Edited text',
  bool confirmed = true,
}) => s.approve(
  draft: draft,
  finalText: text,
  approverName: 'Siti',
  confirmed: confirmed,
  now: now,
);

void main() {
  // UT-22
  test(
    'UT-22 approving twice quickly creates one record with approver and time',
    () async {
      final repo = InMemoryReportRepository();
      final s = ApprovalService(repo);
      final results = await Future.wait([approve(s), approve(s)]);
      final outcomes = results.map((e) => e.outcome).toList();
      expect(outcomes, contains(ApprovalOutcome.approved));
      expect(outcomes, contains(ApprovalOutcome.alreadyApproved));
      final saved = await repo.listReports();
      expect(saved.length, 1);
      expect(repo.saveCalls, 1);
      expect(saved.single.body, 'Edited text'); // staff's final edits (AC2)
      expect(saved.single.approvedBy, 'Siti');
      expect(saved.single.approvedAt, now);
      expect(saved.single.status, ReportStatus.approved);
      expect(saved.single.type, ReportType.aiAssisted);
    },
  );

  test('approving again later also creates nothing new', () async {
    final repo = InMemoryReportRepository();
    final s = ApprovalService(repo);
    await approve(s);
    final again = await approve(s);
    expect(again.outcome, ApprovalOutcome.alreadyApproved);
    expect((await repo.listReports()).length, 1);
  });

  // UT-23
  test('UT-23 empty text cannot be approved', () async {
    final repo = InMemoryReportRepository();
    final r = await approve(ApprovalService(repo), text: '   ');
    expect(r.outcome, ApprovalOutcome.emptyContent);
    expect(repo.saveCalls, 0);
    expect(await repo.listReports(), isEmpty);
  });

  test('WT-10 logic: no confirmation, no approval', () async {
    final repo = InMemoryReportRepository();
    final r = await approve(ApprovalService(repo), confirmed: false);
    expect(r.outcome, ApprovalOutcome.notConfirmed);
    expect(await repo.listReports(), isEmpty);
  });

  test(
    'FR13 AC3 failed save leaves draft unapproved and retry works',
    () async {
      final repo = InMemoryReportRepository()..failNextSave = true;
      final s = ApprovalService(repo);
      expect((await approve(s)).outcome, ApprovalOutcome.saveFailed);
      expect(await repo.listReports(), isEmpty);
      expect((await approve(s)).outcome, ApprovalOutcome.approved);
      expect((await repo.listReports()).length, 1);
    },
  );

  // UT-24
  test('UT-24 regenerate and discard never create a final record', () async {
    final repo = InMemoryReportRepository();
    final ai = FakeAiService(
      'Stock: Paracetamol 500mg expected 50, counted 48.',
    );
    var n = 0;
    final c = DraftController(
      service: ai,
      quota: AiQuota(),
      userId: 'siti',
      newId: () => 'd${++n}',
      today: () => DateTime(2026, 11, 14),
    );
    Future<DraftResult> go() => c.requestDraft(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: [
        {'medicine': 'Paracetamol 500mg', 'expected': 50, 'counted': 48},
      ],
    );
    expect((await go()).outcome, DraftOutcome.created);
    expect((await go()).outcome, DraftOutcome.created); // regenerate
    expect(c.current!.id, 'd2');
    c.discard();
    expect(c.current, isNull);
    expect(await repo.listReports(), isEmpty);
    expect(repo.saveCalls, 0);
  });

  test('blank approver name is refused and nothing is saved', () async {
    final repo = InMemoryReportRepository();
    final s = ApprovalService(repo);
    for (final name in ['', '   ']) {
      final r = await s.approve(
        draft: draft,
        finalText: 'Edited text',
        approverName: name,
        confirmed: true,
        now: now,
      );
      expect(r.outcome, ApprovalOutcome.missingApprover);
    }
    expect(repo.saveCalls, 0);
    expect(
      (await approve(s)).outcome,
      ApprovalOutcome.approved,
    ); // draft not blocked
  });

  test('approver name is trimmed before saving', () async {
    final repo = InMemoryReportRepository();
    final r = await ApprovalService(repo).approve(
      draft: draft,
      finalText: 'Edited text',
      approverName: '  Siti  ',
      confirmed: true,
      now: now,
    );
    expect(r.outcome, ApprovalOutcome.approved);
    expect(r.report!.approvedBy, 'Siti');
  });
}
