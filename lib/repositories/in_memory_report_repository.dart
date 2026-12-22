import '../domain/report/report.dart';
import '../domain/report/report_repository.dart';

/// Stand-in until Firestore is wired in. Also used by tests.
class InMemoryReportRepository implements ReportRepository {
  InMemoryReportRepository([Iterable<Report> initial = const []]) {
    for (final r in initial) {
      _byId[r.id] = r;
    }
  }

  final Map<String, Report> _byId = {};

  /// Tests set these to simulate failures.
  bool failNextList = false;
  bool failNextSave = false;
  int saveCalls = 0;

  @override
  Future<List<Report>> listReports() async {
    if (failNextList) {
      failNextList = false;
      throw ReportRepositoryException('Could not load reports');
    }
    return _byId.values.toList();
  }

  @override
  Future<void> saveApproved(Report report) async {
    saveCalls++;
    if (failNextSave) {
      failNextSave = false;
      throw ReportRepositoryException('Could not save report');
    }
    _byId[report.id] = report; // same id overwrites, never duplicates
  }
}
