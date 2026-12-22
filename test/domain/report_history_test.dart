import 'package:clinicops/domain/report/report.dart';
import 'package:clinicops/domain/report/report_history.dart';
import 'package:clinicops/repositories/in_memory_report_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Report r(String id, DateTime d, ReportKind k, ReportType t, ReportStatus s) =>
    Report(id: id, kind: k, date: d, type: t, status: s, body: 'x');

void main() {
  final a = r('a', DateTime(2026, 11, 12), ReportKind.daily,
      ReportType.standard, ReportStatus.saved);
  final b = r('b', DateTime(2026, 11, 14), ReportKind.handover,
      ReportType.aiAssisted, ReportStatus.approved);
  final c = r('c', DateTime(2026, 11, 13), ReportKind.daily,
      ReportType.aiAssisted, ReportStatus.approved);

  // UT-19
  test('UT-19 history is newest first and shows type and status', () {
    final list = sortNewestFirst([a, b, c]);
    expect(list.map((e) => e.id), ['b', 'c', 'a']);
    expect(list.first.typeLabel, 'AI-assisted');
    expect(list.first.statusLabel, 'Approved');
    expect(list.last.typeLabel, 'Standard');
    expect(list.last.statusLabel, 'Saved');
  });

  test('filter by kind and inclusive date range', () {
    expect(filterReports([a, b, c], kind: ReportKind.daily).map((e) => e.id),
        ['c', 'a']);
    final ranged = filterReports([a, b, c],
        from: DateTime(2026, 11, 13), to: DateTime(2026, 11, 14));
    expect(ranged.map((e) => e.id), ['b', 'c']);
  });

  test('empty list stays empty (FR10 AC3 is shown by the screen)', () {
    expect(sortNewestFirst(const []), isEmpty);
  });

  test('FR10 AC4 retrieval failure does not change saved records', () async {
    final repo = InMemoryReportRepository([a, b]);
    repo.failNextList = true;
    await expectLater(repo.listReports(), throwsA(anything));
    expect((await repo.listReports()).length, 2);
  });
}
