
import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/discrepancy.dart';
import '../logic/expected_import.dart';
import '../models/stock_models.dart';

class StockService {
  StockService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _expected =>
      _db.collection('expectedStock');

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _db.collection('stockCountSessions');

  // ------------------------------------------------------------
  // Expected stock (FR2)

  Stream<List<ExpectedItem>> watchExpected() {
    return _expected
        .orderBy('medicineName')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map(ExpectedItem.fromDoc).toList());
  }

  Map<String, dynamic> _expectedData(
    String name,
    int qty,
    String uid,
    String source,
    String? file,
  ) {
    return {
      'medicineName': name.trim(),
      'expectedQuantity': qty,
      'sourceType': source,
      'importFileName': file,
      'uploadedBy': uid,
      'createdDate': FieldValue.serverTimestamp(),
    };
  }

  Future<void> addExpected(String name, int qty, String uid) {
    if (name.trim().isEmpty || qty < 0) {
      throw ArgumentError('Invalid expected stock details.');
    }

    return _expected
        .doc(medicineSlug(name))
        .set(_expectedData(name, qty, uid, 'manual', null));
  }

  Future<void> importExpected(
    List<ImportRow> rows,
    String uid,
    String fileName,
  ) async {
    final batch = _db.batch();

    for (final row in rows) {
      if (row.medicineName.trim().isEmpty || row.quantity < 0) {
        throw ArgumentError('Invalid expected stock row.');
      }

      batch.set(
        _expected.doc(medicineSlug(row.medicineName)),
        _expectedData(
          row.medicineName,
          row.quantity,
          uid,
          'import',
          fileName,
        ),
      );
    }

    await batch.commit();
  }

  // ------------------------------------------------------------
  // Stock-count sessions (FR1)

  Future<String?> findDraft(String uid) async {
    final snapshot =
        await _sessions.where('createdBy', isEqualTo: uid).get();

    for (final doc in snapshot.docs) {
      if (doc.data()['status'] == 'draft') {
        return doc.id;
      }
    }

    return null;
  }

  Future<String> createDraft(String uid) async {
    final ref = await _sessions.add({
      'createdBy': uid,
      'status': 'draft',
      'sessionDate': FieldValue.serverTimestamp(),
      'itemCount': 0,
      'discrepancyCount': 0,
    });

    return ref.id;
  }

  Future<String> getOrCreateDraft(String uid) async {
    final existingDraft = await findDraft(uid);

    if (existingDraft != null) {
      return existingDraft;
    }

    return createDraft(uid);
  }

  // ------------------------------------------------------------
  // Count records (FR1 + FR3)

  Stream<List<CountEntry>> watchCounts(String sessionId) {
    return _sessions
        .doc(sessionId)
        .collection('counts')
        .orderBy('medicineName')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map(CountEntry.fromDoc).toList());
  }

  Future<void> saveCount(
    String sessionId,
    ExpectedItem item,
    int counted,
    String uid,
  ) {
    if (counted < 0) {
      throw ArgumentError('Count cannot be negative.');
    }

    final result =
        calculateDiscrepancy(item.expectedQuantity, counted);

    if (result == null) {
      throw ArgumentError('Unable to calculate discrepancy.');
    }

    return _sessions
        .doc(sessionId)
        .collection('counts')
        .doc(item.id)
        .set({
      'expectedStockId': item.id,
      'medicineName': item.medicineName,
      'expectedQuantity': item.expectedQuantity,
      'countedQuantity': counted,
      'difference': result.difference,
      'status': result.status.name,
      'userId': uid,
      'countDate': FieldValue.serverTimestamp(),
    });
  }

  // ------------------------------------------------------------
  // Finish session

  Future<({int items, int discrepancies})> finishSession(
    String sessionId,
  ) async {
    final counts =
        await _sessions.doc(sessionId).collection('counts').get();

    if (counts.docs.isEmpty) {
      throw StateError('Record at least one count first.');
    }

    final discrepancyCount = counts.docs
        .where((doc) => doc.data()['status'] != 'none')
        .length;

    await _sessions.doc(sessionId).update({
      'status': 'finished',
      'finishedAt': FieldValue.serverTimestamp(),
      'itemCount': counts.docs.length,
      'discrepancyCount': discrepancyCount,
    });

    return (
      items: counts.docs.length,
      discrepancies: discrepancyCount,
    );
  }
}
