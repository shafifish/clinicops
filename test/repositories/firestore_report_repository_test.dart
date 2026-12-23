import 'package:clinicops/domain/report/report.dart';
import 'package:clinicops/domain/report/report_repository.dart';
import 'package:clinicops/repositories/firestore_report_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreReportRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreReportRepository(firestore: firestore);
  });

  Report validReport() {
    return Report(
      id: 'report-001',
      kind: ReportKind.daily,
      date: DateTime(2026, 12, 23),
      reportingPeriod: '23 December 2026',
      type: ReportType.standard,
      status: ReportStatus.saved,
      body: 'Daily stock report',
      createdBy: 'staff-001',
    );
  }

  group('FirestoreReportRepository', () {
    test('saving the same report twice creates only one record', () async {
      final report = validReport();

      await repository.saveStandard(report);
      await repository.saveStandard(report);

      final snapshot = await firestore.collection('reports').get();

      expect(snapshot.docs, hasLength(1));
      expect(snapshot.docs.first.id, report.id);
      expect(snapshot.docs.first.data()['body'], report.body);
    });

    test('rejects an invalid Standard report', () async {
      final invalidReport = Report(
        id: 'report-invalid',
        kind: ReportKind.daily,
        date: DateTime(2026, 12, 23),
        reportingPeriod: '23 December 2026',
        type: ReportType.standard,
        status: ReportStatus.saved,
        body: '',
        createdBy: 'staff-001',
      );

      expect(
        () => repository.saveStandard(invalidReport),
        throwsA(isA<ReportRepositoryException>()),
      );

      final snapshot = await firestore.collection('reports').get();

      expect(snapshot.docs, isEmpty);
    });
  });
}
