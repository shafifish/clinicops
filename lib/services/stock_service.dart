import 'package:cloud_firestore/cloud_firestore.dart';
import '../logic/discrepancy.dart';
import '../logic/expected_import.dart';
import '../models/stock_models.dart';

class StockService {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _expected => _db.collection('expectedStock');
  CollectionReference<Map<String, dynamic>> get _sessions => _db.collection('stockCountSessions');

  Stream<List<ExpectedItem>> watchExpected() => _expected
      .orderBy('medicineName')
      .snapshots()
      .map((s) => s.docs.map(ExpectedItem.fromDoc).toList());

  Map<String, dynamic> _expectedData(String name, int qty, String uid, String source, String? file) => {
        'medicineName': name.trim(),
        'expectedQuantity': qty,
        'sourceType': source,
        'importFileName': file,
        'uploadedBy': uid,
        'createdDate': FieldValue.serverTimestamp(),
      };

  Future<void> addExpected(String name, int qty, String uid) =>
      _expected.doc(medicineSlug(name)).set(_expectedData(name, qty, uid, 'manual', null));

  Future<void> importExpected(List<ImportRow> rows, String uid, String fileName) async {
    final batch = _db.batch();
    for (final r in rows) {
      batch.set(_expected.doc(medicineSlug(r.medicineName)),
          _expectedData(r.medicineName, r.quantity, uid, 'import', fileName));
    }
    await batch.commit();
  }

  // ---- stock-count session (FR1) ----
  Future<String?> findDraft(String uid) async {
  final q = await _sessions
      .where('status', isEqualTo: 'draft')
      .limit(1)
      .get();

  return q.docs.isEmpty ? null : q.docs.first.id;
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

  /// Saves one count and its discrepancy (FR1 + FR3). One count per item per session.
  Future<void> saveCount(String sessionId, ExpectedItem item, int counted, String uid) {
    final r = calculateDiscrepancy(item.expectedQuantity, counted)!;
    return _sessions.doc(sessionId).collection('counts').doc(item.id).set({
      'expectedStockId': item.id,
      'medicineName': item.medicineName,
      'expectedQuantity': item.expectedQuantity,
      'countedQuantity': counted,
      'difference': r.difference,
      'status': r.status.name,
      'userId': uid,
      'countDate': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<CountEntry>> watchCounts(String sessionId) => _sessions
      .doc(sessionId)
      .collection('counts')
      .orderBy('medicineName')
      .snapshots()
      .map((s) => s.docs.map(CountEntry.fromDoc).toList());

  /// "Finish count": moves the session to history (FR4).
  Future<({int items, int discrepancies})> finishSession(String sessionId) async {
    final counts = await _sessions.doc(sessionId).collection('counts').get();
    if (counts.docs.isEmpty) throw StateError('Record at least one count first.');
    final disc = counts.docs.where((d) => d['status'] != 'none').length;
    await _sessions.doc(sessionId).update({
      'status': 'finished',
      'finishedAt': FieldValue.serverTimestamp(),
      'itemCount': counts.docs.length,
      'discrepancyCount': disc,
    });
    return (items: counts.docs.length, discrepancies: disc);
  }
}
