
import 'report.dart';

class ReportRepositoryException implements Exception {
  ReportRepositoryException(this.message);

  final String message;

  @override
  String toString() => 'ReportRepositoryException: $message';
}

/// The app depends on this interface only.
abstract class ReportRepository {
  /// Retrieves all saved reports.
  Future<List<Report>> listReports();

  /// Saves a Standard report with Saved status.
  Future<void> saveStandard(Report report);

  /// Saves an AI-assisted report after staff approval.
  Future<void> saveApproved(Report report);
}
