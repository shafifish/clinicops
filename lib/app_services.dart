
import 'data.dart';
import 'domain/ai/ai_quota.dart';
import 'domain/report/approval_service.dart';
import 'domain/report/report.dart';
import 'domain/report/report_repository.dart';
import 'repositories/in_memory_report_repository.dart';
import 'repositories/firestore_report_repository.dart';
import 'services/ai_service.dart';
import 'services/demo_ai_service.dart';
import 'services/handover_service.dart';

/// The pieces the screens share.
class AppServices {
  AppServices({
    required this.aiService,
    required this.repository,
    required this.approvals,
    required this.quota,
    this.handoverService,
    String Function()? userIdProvider,
    String Function()? approverNameProvider,
  })  : _userId = userIdProvider ?? _demoUserId,
        _approverName = approverNameProvider ?? _demoApproverName;

  final AiService aiService;
  final ReportRepository repository;
  final ApprovalService approvals;
  final AiQuota quota;
  final HandoverService? handoverService;

  final String Function() _userId;
  final String Function() _approverName;

  String get userId => _userId();

  String get approverName => _approverName();

  static String _demoUserId() => 'demo-user';
  static String _demoApproverName() => AppData.currentUser;

  static DateTime get reportDate => DateTime.now();

  /// In-memory reports and demo AI.
  factory AppServices.demo({
    String Function()? userId,
    String Function()? approverName,
    AiService? aiService,
    HandoverService? handoverService,
  }) {
    final repository = InMemoryReportRepository(_seedReports());

    return AppServices(
      aiService: aiService ?? const DemoAiService(),
      repository: repository,
      approvals: ApprovalService(repository),
      quota: AiQuota(),
      handoverService: handoverService,
      userIdProvider: userId,
      approverNameProvider: approverName,
    );
  }

  /// Firestore-backed production services.
  factory AppServices.production({
    String Function()? userId,
    String Function()? approverName,
    AiService? aiService,
    HandoverService? handoverService,
  }) {
    final repository = FirestoreReportRepository();

    return AppServices(
      aiService: aiService ?? const DemoAiService(),
      repository: repository,
      approvals: ApprovalService(repository),
      quota: AiQuota(),
      handoverService: handoverService,
      userIdProvider: userId,
      approverNameProvider: approverName,
    );
  }

  static AppServices instance = AppServices.demo();

  static void reset() {
    instance = AppServices.demo();
  }

  static List<Report> _seedReports() => [
        Report(
          id: 'rpt-seed-1',
          kind: ReportKind.daily,
          date: DateTime(2026, 11, 13),
          type: ReportType.aiAssisted,
          status: ReportStatus.approved,
          body: 'Daily report, 13 Nov 2026. Twenty items counted, one '
              'discrepancy found (Loratadine 10mg, minus 2). Two activities '
              'recorded. Four tasks open, one overdue.',
          approvedBy: 'Siti',
          approvedAt: DateTime(2026, 11, 13, 18),
        ),
        Report(
          id: 'rpt-seed-2',
          kind: ReportKind.handover,
          date: DateTime(2026, 11, 13),
          type: ReportType.aiAssisted,
          status: ReportStatus.approved,
          body: 'Handover, 13 Nov 2026, morning to evening. Fridge '
              'temperature logged. Recount of ORS sachets still outstanding.',
          approvedBy: 'Aminah',
          approvedAt: DateTime(2026, 11, 13, 19),
        ),
      ];
}
