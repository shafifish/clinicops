
// Activity and Task are hidden: this file uses the domain models.
// Only AppData is still needed from the prototype data (issue #35).
import 'data.dart' hide Activity, Task;
import 'domain/activity/activity.dart';
import 'domain/activity/activity_repository.dart';
import 'domain/ai/ai_quota.dart';
import 'domain/report/approval_service.dart';
import 'domain/report/report.dart';
import 'domain/report/report_repository.dart';
import 'domain/stock/stock_history_repository.dart';
import 'domain/stock/stock_session.dart';
import 'domain/task/task.dart';
import 'domain/task/task_repository.dart';
import 'repositories/firestore_report_repository.dart';
import 'repositories/firestore_stock_history_repository.dart';
import 'repositories/in_memory_report_repository.dart';
import 'repositories/firestore_activity_repository.dart';
import 'repositories/firestore_task_repository.dart';
import 'repositories/in_memory_stock_history_repository.dart';
import 'repositories/in_memory_activity_repository.dart';
import 'repositories/in_memory_task_repository.dart';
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
    StockHistoryRepository? stockHistory,
    TaskRepository? tasks,
    ActivityRepository? activities,
    List<String> Function()? staffNamesProvider,
    String Function()? userIdProvider,
    String Function()? approverNameProvider,
  })  : stockHistory = stockHistory ?? InMemoryStockHistoryRepository(),
        tasks = tasks ?? InMemoryTaskRepository(),
        activities = activities ?? InMemoryActivityRepository(),
        _staffNames = staffNamesProvider ?? _demoStaffNames,
        _userId = userIdProvider ?? _demoUserId,
        _approverName = approverNameProvider ?? _demoApproverName;

  final AiService aiService;
  final ReportRepository repository;
  final ApprovalService approvals;
  final AiQuota quota;
  final HandoverService? handoverService;

  /// Saved stock-count sessions (FR4).
  final StockHistoryRepository stockHistory;

  /// Tasks (FR6).
  final TaskRepository tasks;

  /// Daily activities (FR5).
  final ActivityRepository activities;

  final List<String> Function() _staffNames;

  final String Function() _userId;
  final String Function() _approverName;

  String get userId => _userId();

  String get approverName => _approverName();

  /// Names offered in the assignee dropdown (FR6).
  ///
  /// Firestore rules currently let a signed-in user read only their own
  /// users/{uid} document, so the app cannot list staff. Until that rule
  /// changes this returns a fixed list; swapping it for a real query is
  /// one line here and needs no screen changes.
  List<String> get staffNames => _staffNames();

  static List<String> _demoStaffNames() => AppData.staff;

  static String _demoUserId() => 'demo-user';
  static String _demoApproverName() => AppData.currentUser;

  static DateTime get reportDate => DateTime.now();

  /// In-memory reports and demo services.
  factory AppServices.demo({
    String Function()? userId,
    String Function()? approverName,
    AiService? aiService,
    HandoverService? handoverService,
    StockHistoryRepository? stockHistory,
    TaskRepository? tasks,
    ActivityRepository? activities,
    List<String> Function()? staffNamesProvider,
  }) {
    final repository = InMemoryReportRepository(_seedReports());

    return AppServices(
      aiService: aiService ?? const DemoAiService(),
      repository: repository,
      approvals: ApprovalService(repository),
      quota: AiQuota(),
      handoverService: handoverService,
      stockHistory: stockHistory ?? _seedHistory(),
      tasks: tasks ?? _seedTasks(),
      activities: activities ?? _seedActivities(),
      staffNamesProvider: staffNamesProvider,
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
    StockHistoryRepository? stockHistory,
    TaskRepository? tasks,
    ActivityRepository? activities,
    List<String> Function()? staffNamesProvider,
  }) {
    final repository = FirestoreReportRepository();

    return AppServices(
      aiService: aiService ?? const DemoAiService(),
      repository: repository,
      approvals: ApprovalService(repository),
      quota: AiQuota(),
      handoverService: handoverService,
      stockHistory: stockHistory ?? FirestoreStockHistoryRepository(),
      tasks: tasks ??
          FirestoreTaskRepository(currentUserId: userId ?? _demoUserId),
      activities: activities ??
          FirestoreActivityRepository(
            currentUserId: userId ?? _demoUserId,
          ),
      staffNamesProvider: staffNamesProvider,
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

  /// Fictitious stock-count history for the demo.
  /// Fictitious activities for the demo (BR-10).
  static InMemoryActivityRepository _seedActivities() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return InMemoryActivityRepository([
      Activity(
        id: 'act-seed-1',
        date: today,
        type: 'Delivery',
        description: 'Supplier delivery checked and shelved',
        author: 'Siti',
        recordedAt: today.add(const Duration(hours: 9, minutes: 15)),
        time: '09:15',
      ),
      Activity(
        id: 'act-seed-2',
        date: today,
        type: 'Maintenance',
        description: 'Fridge thermometer replaced',
        author: 'Hafiz',
        recordedAt: today.add(const Duration(hours: 11, minutes: 40)),
        time: '11:40',
      ),
    ]);
  }

  /// Fictitious tasks for the demo (BR-10). Replaced by real ones when
  /// AppServices.production passes FirestoreTaskRepository.
  static InMemoryTaskRepository _seedTasks() {
    final today = DateTime.now();
    DateTime day(int offset) => DateTime(
          today.year,
          today.month,
          today.day + offset,
        );
    return InMemoryTaskRepository([
      Task(
        id: 'task-seed-1',
        title: 'Recount amoxicillin 250mg',
        assignee: 'Aminah',
        due: day(-2),
        priority: TaskPriority.high,
        description: 'Shelf count did not match the expected quantity.',
      ),
      Task(
        id: 'task-seed-2',
        title: 'Call supplier about ORS delivery',
        assignee: 'Hafiz',
        due: day(1),
        priority: TaskPriority.medium,
        status: TaskStatus.inProgress,
      ),
      Task(
        id: 'task-seed-3',
        title: 'Check expiry dates, aisle 2',
        assignee: 'Siti',
        due: day(3),
        priority: TaskPriority.low,
      ),
      Task(
        id: 'task-seed-4',
        title: 'File November delivery notes',
        assignee: 'Siti',
        due: day(-5),
        priority: TaskPriority.low,
        status: TaskStatus.done,
      ),
    ]);
  }

  static InMemoryStockHistoryRepository _seedHistory() {
    const linesWithDiff = [
      StockSessionLine(
        medicineName: 'Amoxicillin 250mg',
        expectedQuantity: 40,
        countedQuantity: 40,
      ),
      StockSessionLine(
        medicineName: 'Loratadine 10mg',
        expectedQuantity: 25,
        countedQuantity: 23,
      ),
      StockSessionLine(
        medicineName: 'ORS sachets',
        expectedQuantity: 60,
        countedQuantity: 62,
      ),
    ];
    const linesClean = [
      StockSessionLine(
        medicineName: 'Paracetamol 500mg',
        expectedQuantity: 120,
        countedQuantity: 120,
      ),
      StockSessionLine(
        medicineName: 'Cetirizine 10mg',
        expectedQuantity: 30,
        countedQuantity: 30,
      ),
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
