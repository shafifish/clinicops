
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clinicops/services/handover_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late HandoverService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = HandoverService(firestore: firestore);
  });

  group('HandoverService save', () {
    test('saves a handover with notes and selected tasks', () async {
      final id = await service.saveHandover(
        shift: 'Morning',
        notes: 'Check remaining stock.',
        selectedTasks: [
          {'title': 'Recount ORS sachets'},
        ],
        createdBy: 'staff-1',
      );

      final doc = await firestore.collection('handovers').doc(id).get();

      expect(doc.exists, isTrue);
      expect(doc.data()?['shift'], 'Morning');
      expect(doc.data()?['notes'], 'Check remaining stock.');
      expect(doc.data()?['createdBy'], 'staff-1');
      expect(doc.data()?['selectedTasks'], [
        {'title': 'Recount ORS sachets'},
      ]);
      expect(doc.data()?['createdAt'], isA<Timestamp>());
    });

    test('trims whitespace from handover notes', () async {
      final id = await service.saveHandover(
        shift: 'Evening',
        notes: '  Check stock levels.  ',
        selectedTasks: [],
        createdBy: 'staff-1',
      );

      final doc = await firestore.collection('handovers').doc(id).get();

      expect(doc.data()?['notes'], 'Check stock levels.');
    });

    test('allows a handover with notes only', () async {
      final id = await service.saveHandover(
        shift: 'Morning',
        notes: 'Important shift update.',
        selectedTasks: [],
        createdBy: 'staff-1',
      );

      expect(
        (await firestore.collection('handovers').doc(id).get()).exists,
        isTrue,
      );
    });

    test('allows a handover with selected tasks only', () async {
      final id = await service.saveHandover(
        shift: 'Evening',
        notes: '',
        selectedTasks: [
          {'title': 'Check expiry dates'},
        ],
        createdBy: 'staff-1',
      );

      expect(
        (await firestore.collection('handovers').doc(id).get()).exists,
        isTrue,
      );
    });

    test('rejects an empty handover', () async {
      expect(
        () => service.saveHandover(
          shift: 'Morning',
          notes: '   ',
          selectedTasks: [],
          createdBy: 'staff-1',
        ),
        throwsArgumentError,
      );

      expect(
        (await firestore.collection('handovers').get()).docs,
        isEmpty,
      );
    });

    test('rejects an empty creator ID', () async {
      expect(
        () => service.saveHandover(
          shift: 'Morning',
          notes: 'Shift update.',
          selectedTasks: [],
          createdBy: '  ',
        ),
        throwsArgumentError,
      );

      expect(
        (await firestore.collection('handovers').get()).docs,
        isEmpty,
      );
    });
  });

  group('HandoverService history', () {
    test('returns handovers newest first', () async {
      await firestore.collection('handovers').doc('older').set({
        'shift': 'Morning',
        'notes': 'Older handover',
        'selectedTasks': [],
        'createdBy': 'staff-1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 22)),
      });

      await firestore.collection('handovers').doc('newer').set({
        'shift': 'Evening',
        'notes': 'Newer handover',
        'selectedTasks': [],
        'createdBy': 'staff-2',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 23)),
      });

      final records = await service.watchHandovers().first;

      expect(records, hasLength(2));
      expect(records.first.id, 'newer');
      expect(records.last.id, 'older');
    });

    test('converts Firestore documents into HandoverRecord objects',
        () async {
      await firestore.collection('handovers').doc('handover-1').set({
        'shift': 'Morning',
        'notes': 'Check remaining stock.',
        'selectedTasks': [
          {'title': 'Recount ORS sachets'},
        ],
        'createdBy': 'staff-1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 23)),
      });

      final records = await service.watchHandovers().first;
      final record = records.first;

      expect(record, isA<HandoverRecord>());
      expect(record.id, 'handover-1');
      expect(record.shift, 'Morning');
      expect(record.notes, 'Check remaining stock.');
      expect(record.createdBy, 'staff-1');
      expect(record.selectedTasks.first['title'], 'Recount ORS sachets');
    });
  });
}
