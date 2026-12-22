import 'report.dart';

class ReportRepositoryException implements Exception {
  ReportRepositoryException(this.message);
  final String message;
  @override
  String toString() => 'ReportRepositoryException: $message';
}

/// The app depends on this interface only. A Firestore version comes later.
abstract class ReportRepository {
  /// Throws [ReportRepositoryException] on failure. Never changes records.
  Future<List<Report>> listReports();

  /// Saves one approved report. Saving the same id again must not create a
  /// second record. Throws [ReportRepositoryException] on failure.
  Future<void> saveApproved(Report report);
}
