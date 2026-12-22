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
    this.userId = 'demo-user',
    this.approverName = AppData.currentUser,
  });

  final AiService aiService;
  final ReportRepository repository;
  final ApprovalService approvals;
  final AiQuota quota;
  final String userId;
  final String approverName;

  /// The day the prototype data (data.dart) belongs to.
  static final DateTime reportDate = DateTime(2026, 11, 14);

  /// Prototype setup: in-memory reports and the offline demo "AI".
  factory AppServices.demo() {
    final repository = InMemoryReportRepository(_seedReports());
    return AppServices(
      aiService: const DemoAiService(),
      repository: repository,
      approvals: ApprovalService(repository),
      quota: AiQuota(),
    );
  }

  /// Used by main.dart. Tests replace it before building the app.
  static AppServices instance = AppServices.demo();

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
