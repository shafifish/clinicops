
import '../domain/report/report.dart';
import '../domain/report/report_repository.dart';

/// Temporary repository used by tests and demo mode.
class InMemoryReportRepository implements ReportRepository {
  InMemoryReportRepository([Iterable<Report> initial = const []]) {
    for (final report in initial) {
      _byId[report.id] = report;
    }
  }

  final Map<String, Report> _byId = {};

  /// Tests can use these to simulate failures.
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
  Future<void> saveStandard(Report report) async {
    saveCalls++;

    if (failNextSave) {
      failNextSave = false;
      throw ReportRepositoryException('Could not save report');
    }

    if (report.type != ReportType.standard ||
        report.status != ReportStatus.saved) {
      throw ReportRepositoryException(
        'Only Standard reports with Saved status can be saved here.',
      );
    }

    _byId[report.id] = report;
  }

  @override
  Future<void> saveApproved(Report report) async {
    saveCalls++;

    if (failNextSave) {
      failNextSave = false;
      throw ReportRepositoryException('Could not save report');
    }

    if (report.type != ReportType.aiAssisted ||
        report.status != ReportStatus.approved) {
      throw ReportRepositoryException(
        'Only approved AI-assisted reports can be saved here.',
      );
    }

    _byId[report.id] = report;
  }
}
