import 'data.dart';
import 'domain/ai/ai_quota.dart';
import 'domain/report/approval_service.dart';
import 'domain/report/report.dart';
import 'domain/report/report_repository.dart';
import 'domain/stock/stock_history_repository.dart';
import 'domain/stock/stock_session.dart';
import 'repositories/in_memory_report_repository.dart';
import 'repositories/in_memory_stock_history_repository.dart';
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
    StockHistoryRepository? stockHistory,
    String Function()? userIdProvider,
    String Function()? approverNameProvider,
  })  : stockHistory = stockHistory ?? InMemoryStockHistoryRepository(),
        _userId = userIdProvider ?? _demoUserId,
        _approverName = approverNameProvider ?? _demoApproverName;

  final AiService aiService;
  final ReportRepository repository;
  final ApprovalService approvals;
  final AiQuota quota;

  /// Saved stock-count sessions (FR4). Swap this for
  /// FirestoreStockHistoryRepository in main.dart once the clinic's real
  /// sessions are in Firestore; no screen changes are needed.
  final StockHistoryRepository stockHistory;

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
  ///
  /// [stockHistory] replaces the fictitious demo sessions (main.dart passes
  /// FirestoreStockHistoryRepository so FR4 reads the counts FR1-FR3 saves).
  factory AppServices.demo({
    String Function()? userId,
    String Function()? approverName,
    AiService? aiService,
    StockHistoryRepository? stockHistory,
  }) {
    final repository = InMemoryReportRepository(_seedReports());
    return AppServices(
      aiService: aiService ?? const DemoAiService(),
      repository: repository,
      approvals: ApprovalService(repository),
      quota: AiQuota(),
      stockHistory: stockHistory ?? _seedHistory(),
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

  /// Fictitious stock-count history for the demo (BR-10). Replaced by real
  /// sessions when main.dart passes FirestoreStockHistoryRepository.
  static InMemoryStockHistoryRepository _seedHistory() {
    const linesWithDiff = [
      StockSessionLine(
          medicineName: 'Amoxicillin 250mg',
          expectedQuantity: 40,
          countedQuantity: 40),
      StockSessionLine(
          medicineName: 'Loratadine 10mg',
          expectedQuantity: 25,
          countedQuantity: 23),
      StockSessionLine(
          medicineName: 'ORS sachets',
          expectedQuantity: 60,
          countedQuantity: 62),
    ];
    const linesClean = [
      StockSessionLine(
          medicineName: 'Paracetamol 500mg',
          expectedQuantity: 120,
          countedQuantity: 120),
      StockSessionLine(
          medicineName: 'Cetirizine 10mg',
          expectedQuantity: 30,
          countedQuantity: 30),
    ];

    return InMemoryStockHistoryRepository(
      sessions: [
        summarise(
          id: 'sess-seed-1',
          date: DateTime(2026, 11, 13),
          recordedBy: 'demo-user',
          lines: linesWithDiff,
        ),
        summarise(
          id: 'sess-seed-2',
          date: DateTime(2026, 11, 11),
          recordedBy: 'uid-aminah',
          lines: linesClean,
        ),
      ],
      lines: const {
        'sess-seed-1': linesWithDiff,
        'sess-seed-2': linesClean,
      },
    );
  }
}
