import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clinicops/logic/discrepancy.dart';
import 'package:clinicops/models/stock_models.dart';
import 'package:clinicops/services/stock_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late StockService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = StockService(firestore: firestore);
  });

  group('StockService shared drafts', () {
    test('reuses the same draft for sequential requests by different staff',
        () async {
      final firstId = await service.getOrCreateDraft('staff-1');
      final secondId = await service.getOrCreateDraft('staff-2');

      expect(secondId, firstId);

      final session = await firestore
          .collection('stockCountSessions')
          .doc(firstId)
          .get();

      expect(session.data()?['status'], 'draft');
      expect(session.data()?['createdBy'], 'staff-1');
    });

    test('findDraft returns null when no draft exists', () async {
      expect(await service.findDraft(), isNull);
    });

    test('adopts a draft created before the shared pointer existed', () async {
      const oldDraftId = 'legacy-draft';
      await firestore.collection('stockCountSessions').doc(oldDraftId).set({
        'createdBy': 'staff-1',
        'status': 'draft',
        'itemCount': 0,
        'discrepancyCount': 0,
      });

      final foundId = await service.getOrCreateDraft('staff-2');

      expect(foundId, oldDraftId);
    });

    test('creates a draft when no existing draft is found', () async {
      final sessionId = await service.getOrCreateDraft('staff-1');

      final session = await firestore
          .collection('stockCountSessions')
          .doc(sessionId)
          .get();

      expect(session.exists, isTrue);
      expect(session.data()?['status'], 'draft');
      expect(session.data()?['createdBy'], 'staff-1');
      expect(session.data()?['countRevision'], 0);
    });
  });

  group('StockService count records', () {
    test('saves count and calculates shortage correctly', () async {
      final sessionId = await service.createDraft('staff-1');
      const item = ExpectedItem(
        'paracetamol_500mg',
        'Paracetamol 500mg',
        100,
      );

      await service.saveCount(sessionId, item, 90, 'staff-2');

      final count = await firestore
          .collection('stockCountSessions')
          .doc(sessionId)
          .collection('counts')
          .doc(item.id)
          .get();

      expect(count.data()?['expectedQuantity'], 100);
      expect(count.data()?['countedQuantity'], 90);
      expect(count.data()?['difference'], -10);
      expect(count.data()?['status'], DiscrepancyStatus.shortage.name);
      expect(count.data()?['userId'], 'staff-2');

      final session = await firestore
          .collection('stockCountSessions')
          .doc(sessionId)
          .get();

      expect(session.data()?['countRevision'], 1);
    });

    test('rejects a negative counted quantity', () async {
      final sessionId = await service.createDraft('staff-1');
      const item = ExpectedItem('ors', 'ORS', 12);

      await expectLater(
        service.saveCount(sessionId, item, -1, 'staff-1'),
        throwsArgumentError,
      );

      final counts = await firestore
          .collection('stockCountSessions')
          .doc(sessionId)
          .collection('counts')
          .get();

      expect(counts.docs, isEmpty);
    });

    test('rejects saving a count after the session is finished', () async {
      final sessionId = await service.createDraft('staff-1');
      const item = ExpectedItem('ors', 'ORS', 12);

      await service.saveCount(sessionId, item, 12, 'staff-1');
      await service.finishSession(sessionId);

      await expectLater(
        service.saveCount(sessionId, item, 10, 'staff-2'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('StockService finish session', () {
    test('rejects finishing a session with no counts', () async {
      final sessionId = await service.createDraft('staff-1');

      await expectLater(
        service.finishSession(sessionId),
        throwsA(isA<StateError>()),
      );

      final session = await firestore
          .collection('stockCountSessions')
          .doc(sessionId)
          .get();

      expect(session.data()?['status'], 'draft');
    });

    test('calculates totals and marks the session finished', () async {
      final sessionId = await service.createDraft('staff-1');

      const paracetamol = ExpectedItem(
        'paracetamol_500mg',
        'Paracetamol 500mg',
        100,
      );
      const amoxicillin = ExpectedItem(
        'amoxicillin_250mg',
        'Amoxicillin 250mg',
        40,
      );
      const ors = ExpectedItem('ors', 'ORS', 12);

      await service.saveCount(sessionId, paracetamol, 90, 'staff-1');
      await service.saveCount(sessionId, amoxicillin, 45, 'staff-2');
      await service.saveCount(sessionId, ors, 12, 'staff-1');

      final result = await service.finishSession(sessionId);

      expect(result.items, 3);
      expect(result.discrepancies, 2);

      final session = await firestore
          .collection('stockCountSessions')
          .doc(sessionId)
          .get();

      expect(session.data()?['status'], 'finished');
      expect(session.data()?['itemCount'], 3);
      expect(session.data()?['discrepancyCount'], 2);
      expect(session.data()?['finishedAt'], isNotNull);
    });

    test('rejects finishing the same session twice', () async {
      final sessionId = await service.createDraft('staff-1');
      const item = ExpectedItem('ors', 'ORS', 12);

      await service.saveCount(sessionId, item, 12, 'staff-1');
      await service.finishSession(sessionId);

      await expectLater(
        service.finishSession(sessionId),
        throwsA(isA<StateError>()),
      );
    });
  });
}
