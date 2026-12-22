import 'package:clinicops/app_services.dart';
import 'package:clinicops/domain/ai/ai_draft.dart';
import 'package:clinicops/domain/ai/ai_quota.dart';
import 'package:clinicops/domain/report/approval_service.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:clinicops/repositories/in_memory_report_repository.dart';
import 'package:clinicops/screens/ai_review_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../fakes/fake_ai_service.dart';

const _reply =
    'Stock\nParacetamol 500mg expected 50, counted 48, difference -2.';

final _args = AiReviewArgs(
  title: 'Daily report',
  kind: ReportKind.daily,
  date: DateTime(2026, 11, 14),
  stock: const [
    {'medicine': 'Paracetamol 500mg', 'expected': 50, 'counted': 48, 'difference': -2},
  ],
);

AppServices _services(
  FakeAiService ai, {
  InMemoryReportRepository? repository,
  AiQuota? quota,
  String Function()? approverName,
}) {
  final repo = repository ?? InMemoryReportRepository();
  return AppServices(
    aiService: ai,
    repository: repo,
    approvals: ApprovalService(repo),
    quota: quota ?? AiQuota(),
    approverNameProvider: approverName,
  );
}

Future<void> _open(
  WidgetTester tester,
  AppServices services,
  AiReviewArgs args,
) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    Provider<AppServices>.value(
      value: services,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<String>(
                    settings: RouteSettings(arguments: args),
                    builder: (_) => const AiReviewScreen(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

String _draftText(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

VoidCallback? _approveAction(WidgetTester tester) => tester
    .widget<FilledButton>(find.widgetWithText(FilledButton, 'Approve'))
    .onPressed;

void main() {
  testWidgets('WT-09: the draft shows the "not final" label', (tester) async {
    await _open(tester, _services(FakeAiService(_reply)), _args);

    expect(find.text(AiDraft.label), findsOneWidget);
    expect(_draftText(tester), _reply);
  });

  testWidgets('WT-10: Approve stays off until the check box is ticked', (
    tester,
  ) async {
    await _open(tester, _services(FakeAiService(_reply)), _args);

    expect(_approveAction(tester), isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(_approveAction(tester), isNotNull);
  });

  testWidgets('approving saves one AI-assisted approved report', (
    tester,
  ) async {
    final repo = InMemoryReportRepository();
    await _open(tester, _services(FakeAiService(_reply), repository: repo), _args);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();

    final saved = await repo.listReports();
    expect(saved, hasLength(1));
    expect(saved.single.type, ReportType.aiAssisted);
    expect(saved.single.status, ReportStatus.approved);
    expect(saved.single.approvedBy, 'Siti');
    expect(saved.single.body, _reply);
    expect(find.byType(AiReviewScreen), findsNothing); // screen closed
  });

  testWidgets('the approver is the signed-in person, not a fixed name', (
    tester,
  ) async {
    final repo = InMemoryReportRepository();
    final services = _services(
      FakeAiService(_reply),
      repository: repo,
      approverName: () => 'Aminah',
    );
    await _open(tester, services, _args);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();

    final saved = await repo.listReports();
    expect(saved.single.approvedBy, 'Aminah');
  });

  testWidgets('no approver name: approval is refused and nothing is saved', (
    tester,
  ) async {
    final repo = InMemoryReportRepository();
    final services = _services(
      FakeAiService(_reply),
      repository: repo,
      approverName: () => '   ',
    );
    await _open(tester, services, _args);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Your name is missing'), findsOneWidget);
    expect(find.byType(AiReviewScreen), findsOneWidget);
    expect(await repo.listReports(), isEmpty);
  });

  testWidgets('the edited text is what gets approved', (tester) async {
    final repo = InMemoryReportRepository();
    await _open(tester, _services(FakeAiService(_reply), repository: repo), _args);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Edit'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Checked by staff, 50 counted 48');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();

    final saved = await repo.listReports();
    expect(saved.single.body, 'Checked by staff, 50 counted 48');
  });

  testWidgets('a failed save keeps the draft on screen', (tester) async {
    final repo = InMemoryReportRepository()..failNextSave = true;
    await _open(tester, _services(FakeAiService(_reply), repository: repo), _args);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();

    expect(find.byType(AiReviewScreen), findsOneWidget);
    expect(find.textContaining('Could not save the report'), findsOneWidget);
    expect(await repo.listReports(), isEmpty);
  });

  testWidgets('a failing AI service shows a message and Try again works', (
    tester,
  ) async {
    final ai = FakeAiService(_reply)..error = Exception('boom');
    await _open(tester, _services(ai), _args);

    expect(find.text(AiDraft.label), findsOneWidget); // banner is always there
    expect(find.text('Try again'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Approve'), findsNothing);

    ai.error = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(_draftText(tester), _reply);
    expect(ai.calls, 2);
  });

  testWidgets('no records: message shown and the AI is not called', (
    tester,
  ) async {
    final ai = FakeAiService(_reply);
    final empty = AiReviewArgs(
      title: 'Daily report',
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
    );
    await _open(tester, _services(ai), empty);

    expect(find.textContaining('There are no records to summarise'), findsOneWidget);
    expect(ai.calls, 0);
  });

  testWidgets('daily limit reached: message shown and the AI is not called', (
    tester,
  ) async {
    final ai = FakeAiService(_reply);
    final quota = AiQuota(dailyLimit: 1)..tryConsume('demo-user', DateTime.now());
    await _open(tester, _services(ai, quota: quota), _args);

    expect(find.textContaining('AI requests for today'), findsOneWidget);
    expect(ai.calls, 0);
  });

  testWidgets('Regenerate asks first, and Cancel makes no new request', (
    tester,
  ) async {
    final ai = FakeAiService(_reply);
    await _open(tester, _services(ai), _args);
    expect(ai.calls, 1);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Regenerate'));
    await tester.pumpAndSettle();
    expect(find.text('Regenerate draft?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(ai.calls, 1);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Regenerate'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Regenerate'));
    await tester.pumpAndSettle();
    expect(ai.calls, 2);
  });

  testWidgets('the chosen language is sent with the request', (tester) async {
    final ai = FakeAiService(_reply);
    await _open(tester, _services(ai), _args);

    ai.reply = 'Stok\nParacetamol 500mg dijangka 50, dikira 48, perbezaan -2.';
    await tester.tap(find.text('B. Malaysia'));
    await tester.pump();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Regenerate'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Regenerate'));
    await tester.pumpAndSettle();

    expect(ai.lastPayload!.language, AiLanguage.bahasaMalaysia);
  });
}
