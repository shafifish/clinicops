import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/report/report.dart';
import '../domain/report/report_repository.dart';

/// Stores and retrieves reports using Cloud Firestore.
class FirestoreReportRepository implements ReportRepository {
  FirestoreReportRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('reports');

  @override
  Future<List<Report>> listReports() async {
    try {
      final snapshot = await _reports
          .orderBy('date', descending: true)
          .limit(100)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();

        return Report(
          id: doc.id,
          kind: ReportKind.values.byName(data['kind'] as String),
          date: (data['date'] as Timestamp).toDate(),
          reportingPeriod: data['reportingPeriod'] as String?,
          type: ReportType.values.byName(data['type'] as String),
          status: ReportStatus.values.byName(data['status'] as String),
          body: data['body'] as String,
          createdBy: data['createdBy'] as String?,
          approvedBy: data['approvedBy'] as String?,
          approvedAt: (data['approvedAt'] as Timestamp?)?.toDate(),
        );
      }).toList();
    } catch (e) {
      throw ReportRepositoryException(
        'Could not load reports. Please try again.',
      );
    }
  }

  @override
  Future<void> saveStandard(Report report) async {
    if (report.type != ReportType.standard ||
        report.status != ReportStatus.saved ||
        report.body.trim().isEmpty ||
        report.createdBy?.trim().isEmpty != false ||
        report.reportingPeriod?.trim().isEmpty != false) {
      throw ReportRepositoryException(
        'Invalid Standard report. Check its content, creator and reporting period.',
      );
    }

    await _saveNewReport(report);
  }

  @override
  Future<void> saveApproved(Report report) async {
    if (report.type != ReportType.aiAssisted ||
        report.status != ReportStatus.approved ||
        report.body.trim().isEmpty ||
        report.approvedBy?.trim().isEmpty != false ||
        report.approvedAt == null) {
      throw ReportRepositoryException('Invalid approved AI-assisted report.');
    }

    await _saveNewReport(report);
  }

  /// Creates a report only if its ID does not already exist.
  /// This avoids duplicate records and does not update existing reports.
  Future<void> _saveNewReport(Report report) async {
    try {
      final reference = _reports.doc(report.id);

      await _db.runTransaction((transaction) async {
        final existing = await transaction.get(reference);

        if (existing.exists) {
          return;
        }

        transaction.set(reference, {
          'kind': report.kind.name,
          'date': Timestamp.fromDate(report.date),
          'reportingPeriod': report.reportingPeriod,
          'type': report.type.name,
          'status': report.status.name,
          'body': report.body.trim(),
          if (report.createdBy != null) 'createdBy': report.createdBy,
          if (report.approvedBy != null) 'approvedBy': report.approvedBy,
          if (report.approvedAt != null)
            'approvedAt': Timestamp.fromDate(report.approvedAt!),
        });
      });
    } catch (e) {
      throw ReportRepositoryException('Could not save the report. Try again.');
    }
  }
}
