import 'package:clinicops/app_services.dart';
import 'package:clinicops/domain/ai/ai_quota.dart';
import 'package:clinicops/domain/report/approval_service.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:clinicops/repositories/in_memory_report_repository.dart';
import 'package:clinicops/screens/report_history_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../fakes/fake_ai_service.dart';

final _reports = [
  Report(
    id: 'a',
    kind: ReportKind.daily,
    date: DateTime(2026, 11, 13),
    type: ReportType.aiAssisted,
    status: ReportStatus.approved,
    body: 'AI daily body',
    approvedBy: 'Siti',
    approvedAt: DateTime(2026, 11, 13, 18),
  ),
  Report(
    id: 'b',
    kind: ReportKind.handover,
    date: DateTime(2026, 11, 12),
    type: ReportType.standard,
    status: ReportStatus.saved,
    body: 'Standard handover body',
  ),
  Report(
    id: 'c',
    kind: ReportKind.daily,
    date: DateTime(2026, 11, 10),
    type: ReportType.standard,
    status: ReportStatus.saved,
    body: 'Older standard daily body',
  ),
];

Future<void> _show(WidgetTester tester, InMemoryReportRepository repo) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final services = AppServices(
    aiService: FakeAiService(''),
    repository: repo,
    approvals: ApprovalService(repo),
    quota: AiQuota(),
  );
  await tester.pumpWidget(
    Provider<AppServices>.value(
      value: services,
      child: const MaterialApp(home: ReportHistoryScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists reports newest first with type and status labels', (
    tester,
  ) async {
    await _show(tester, InMemoryReportRepository(_reports));

    final newest = tester.getTopLeft(find.textContaining('13 Nov 2026')).dy;
    final middle = tester.getTopLeft(find.textContaining('12 Nov 2026')).dy;
    final oldest = tester.getTopLeft(find.textContaining('10 Nov 2026')).dy;
    expect(newest < middle, isTrue);
    expect(middle < oldest, isTrue);

    expect(find.textContaining('AI-assisted - Approved by Siti'), findsOneWidget);
    expect(find.textContaining('Standard - Saved'), findsNWidgets(2));
  });

  testWidgets('the Handover filter shows only handover notes', (tester) async {
    await _show(tester, InMemoryReportRepository(_reports));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Handover'));
    await tester.pumpAndSettle();

    expect(find.text('Handover note'), findsOneWidget);
    expect(find.text('Daily report'), findsNothing);
  });

  testWidgets('searching by date narrows the list', (tester) async {
    await _show(tester, InMemoryReportRepository(_reports));

    await tester.enterText(find.byType(TextField), '10 nov');
    await tester.pumpAndSettle();

    expect(find.text('Daily report'), findsOneWidget);
    expect(find.textContaining('10 Nov 2026'), findsOneWidget);
    expect(find.textContaining('13 Nov 2026'), findsNothing);
  });

  testWidgets('tapping a report shows its text', (tester) async {
    await _show(tester, InMemoryReportRepository(_reports));

    await tester.tap(find.textContaining('12 Nov 2026'));
    await tester.pumpAndSettle();

    expect(find.text('Standard handover body'), findsOneWidget);
  });

  testWidgets('a load error shows a message and Retry reloads', (tester) async {
    final repo = InMemoryReportRepository(_reports)..failNextList = true;
    await _show(tester, repo);

    expect(find.text('Reports could not be loaded.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.textContaining('13 Nov 2026'), findsOneWidget);
  });

  testWidgets('an empty history shows a message', (tester) async {
    await _show(tester, InMemoryReportRepository());

    expect(find.text('No saved reports match'), findsOneWidget);
  });
}
