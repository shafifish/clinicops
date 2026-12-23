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
        .map((snapshot) => snapshot.docs.map(ExpectedItem.fromDoc).toList());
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
    final trimmedName = name.trim();
    final slug = medicineSlug(trimmedName);

    if (trimmedName.isEmpty || slug.isEmpty || qty < 0) {
      throw ArgumentError('Invalid expected stock details.');
    }

    return _expected
        .doc(slug)
        .set(_expectedData(trimmedName, qty, uid, 'manual', null));
  }

  Future<void> importExpected(
    List<ImportRow> rows,
    String uid,
    String fileName,
  ) async {
    if (rows.isEmpty) {
      throw ArgumentError('The import contains no valid rows.');
    }

    final batch = _db.batch();
    final seenSlugs = <String, String>{};

    // Validate every row before writing anything.
    for (final row in rows) {
      final name = row.medicineName.trim();
      final slug = medicineSlug(name);

      if (name.isEmpty || slug.isEmpty || row.quantity < 0) {
        throw ArgumentError(
          'Invalid expected stock row: ${row.medicineName}.',
        );
      }

      // Different names can produce the same Firestore document ID.
      // Reject them rather than silently overwriting an earlier row.
      if (seenSlugs.containsKey(slug)) {
        final previousName = seenSlugs[slug];

        throw ArgumentError(
          'Duplicate medicine entries: "$previousName" and "$name" '
          'refer to the same stock item.',
        );
      }

      seenSlugs[slug] = name;

      batch.set(
        _expected.doc(slug),
        _expectedData(name, row.quantity, uid, 'import', fileName),
      );
    }

    await batch.commit();
  }

  // ------------------------------------------------------------
  // Stock-count sessions (FR1)

  /// Returns the current shared draft.
  ///
  /// All active staff can access the same draft.
  Future<String?> findDraft() async {
    final snapshot = await _sessions
        .where('status', isEqualTo: 'draft')
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    return snapshot.docs.first.id;
  }

  /// Creates a shared draft if one does not already exist.
  ///
  /// The original creator remains recorded in createdBy.
  Future<String> createDraft(String uid) async {
    final existingDraftId = await findDraft();

    if (existingDraftId != null) {
      return existingDraftId;
    }

    final draft = await _sessions.add({
      'createdBy': uid,
      'status': 'draft',
      'sessionDate': FieldValue.serverTimestamp(),
      'itemCount': 0,
      'discrepancyCount': 0,
      'countRevision': 0,
    });

    return draft.id;
  }

  /// Allows all staff to continue the same existing draft.
  Future<String> getOrCreateDraft(String uid) {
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
        .map((snapshot) => snapshot.docs.map(CountEntry.fromDoc).toList());
  }

  Future<void> saveCount(
    String sessionId,
    ExpectedItem item,
    int counted,
    String uid,
  ) async {
    if (counted < 0) {
      throw ArgumentError('Count cannot be negative.');
    }

    final result = calculateDiscrepancy(item.expectedQuantity, counted);

    if (result == null) {
      throw ArgumentError('Unable to calculate discrepancy.');
    }

    final sessionRef = _sessions.doc(sessionId);
    final countRef = sessionRef.collection('counts').doc(item.id);

    await _db.runTransaction((transaction) async {
      // Read the parent session before writing either document.
      final sessionSnapshot = await transaction.get(sessionRef);

      if (!sessionSnapshot.exists) {
        throw StateError('Stock-count session does not exist.');
      }

      final sessionData = sessionSnapshot.data()!;

      if (sessionData['status'] != 'draft') {
        throw StateError('This stock-count session is no longer open.');
      }

      final currentRevision =
          (sessionData['countRevision'] as num?)?.toInt() ?? 0;

      // Save the medicine count and increment the session revision
      // together, so finishing the session can detect concurrent saves.
      transaction.set(countRef, {
        'expectedStockId': item.id,
        'medicineName': item.medicineName,
        'expectedQuantity': item.expectedQuantity,
        'countedQuantity': counted,
        'difference': result.difference,
        'status': result.status.name,
        'userId': uid,
        'countDate': FieldValue.serverTimestamp(),
      });

      transaction.update(
        sessionRef,
        {'countRevision': currentRevision + 1},
      );
    });
  }

  // ------------------------------------------------------------
  // Finish session (FR1)

  Future<({int items, int discrepancies})> finishSession(
    String sessionId,
  ) async {
    final sessionRef = _sessions.doc(sessionId);
    final countsRef = sessionRef.collection('counts');

    // Read the session revision before reading its count records.
    final initialSession = await sessionRef.get();

    if (!initialSession.exists) {
      throw StateError('Stock-count session does not exist.');
    }

    if (initialSession.data()?['status'] != 'draft') {
      throw StateError(
        'This stock-count session has already been finished.',
      );
    }

    final initialRevision =
        (initialSession.data()?['countRevision'] as num?)?.toInt() ?? 0;

    final countsSnapshot = await countsRef.get();

    if (countsSnapshot.docs.isEmpty) {
      throw StateError('Record at least one count first.');
    }

    final itemCount = countsSnapshot.docs.length;

    final discrepancyCount = countsSnapshot.docs
        .where((doc) => doc.data()['status'] != 'none')
        .length;

    // Verify that no count was added or changed while the count list
    // was being read. saveCount() also updates countRevision, so
    // concurrent saves conflict with this transaction.
    return _db.runTransaction((transaction) async {
      final currentSession = await transaction.get(sessionRef);

      if (!currentSession.exists) {
        throw StateError('Stock-count session does not exist.');
      }

      final currentData = currentSession.data()!;

      if (currentData['status'] != 'draft') {
        throw StateError(
          'This stock-count session has already been finished.',
        );
      }

      final currentRevision =
          (currentData['countRevision'] as num?)?.toInt() ?? 0;

      if (currentRevision != initialRevision) {
        throw StateError(
          'Stock counts changed while finishing. Please try again.',
        );
      }

      transaction.update(sessionRef, {
        'status': 'finished',
        'finishedAt': FieldValue.serverTimestamp(),
        'itemCount': itemCount,
        'discrepancyCount': discrepancyCount,
      });

      return (items: itemCount, discrepancies: discrepancyCount);
    });
  }
}