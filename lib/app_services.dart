import 'data.dart';
import 'domain/ai/ai_quota.dart';
import 'domain/report/approval_service.dart';
import 'domain/report/report.dart';
import 'domain/report/report_repository.dart';
import 'repositories/in_memory_report_repository.dart';
import 'services/ai_service.dart';
import 'services/demo_ai_service.dart';

/// The pieces the screens share. Screens read this through Provider and talk
/// to the interfaces only, so the in-memory parts can be swapped for Firestore
/// and the Cloud Function without touching the screens.
class AppServices {
  AppServices({
    required this.aiService,
    required this.repository,
    required this.approvals,
    required this.quota,
    String Function()? userIdProvider,
    String Function()? approverNameProvider,
  })  : _userId = userIdProvider ?? _demoUserId,
        _approverName = approverNameProvider ?? _demoApproverName;

  final AiService aiService;
  final ReportRepository repository;
  final ApprovalService approvals;
  final AiQuota quota;
  final String Function() _userId;
  final String Function() _approverName;

  /// Who is signed in right now. Read each time, so it follows sign-in and
  /// sign-out. Used for the daily AI limit.
  String get userId => _userId();

  /// Name saved as the approver of a report (FR13). An empty name makes
  /// ApprovalService refuse the approval.
  String get approverName => _approverName();

  static String _demoUserId() => 'demo-user';
  static String _demoApproverName() => AppData.currentUser;

  /// The date a new report or handover is for: today.
  static DateTime get reportDate => DateTime.now();

  /// In-memory reports and the offline demo "AI". main.dart passes the
  /// signed-in user (Firebase Auth); tests and the demo use fixed names.
  ///
  /// [aiService] replaces the offline demo "AI" (main.dart passes the real
  /// Cloud Function service when the run is set up for it).
  factory AppServices.demo({
    String Function()? userId,
    String Function()? approverName,
    AiService? aiService,
  }) {
    final repository = InMemoryReportRepository(_seedReports());
    return AppServices(
      aiService: aiService ?? const DemoAiService(),
      repository: repository,
      approvals: ApprovalService(repository),
      quota: AiQuota(),
      userIdProvider: userId,
      approverNameProvider: approverName,
    );
  }

  /// Used by main.dart. Tests that touch it call reset() afterwards.
  static AppServices instance = AppServices.demo();

  /// Puts back the plain demo setup.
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
