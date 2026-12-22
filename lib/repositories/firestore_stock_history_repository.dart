import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/stock/stock_history_repository.dart';
import '../domain/stock/stock_session.dart';

/// Reads the sessions Fadzilah's StockService writes (FR1 to FR3) and turns
/// them into the plain FR4 history models.
///
/// Only sessions marked `finished` appear. Drafts stay out of history, which
/// is what StockService.finishSession means by "moves the session to history".
class FirestoreStockHistoryRepository implements StockHistoryRepository {
  FirestoreStockHistoryRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _db.collection('stockCountSessions');

  @override
  Stream<List<StockSessionSummary>> watchSessions() {
    // Equality filter only, with the ordering done in Dart by newestFirst.
    // An orderBy here would need a composite index in Firestore, which the
    // team cannot deploy on the Spark plan setup (C9, A9).
    return _sessions
        .where('status', isEqualTo: 'finished')
        .snapshots()
        .map((snap) => newestFirst(snap.docs.map(_toSummary)))
        .handleError(
          (Object e) => throw StockHistoryException(
            'Could not load stock-count history: $e',
          ),
        );
  }

  @override
  Future<List<StockSessionLine>> linesFor(String sessionId) async {
    try {
      final snap = await _sessions
          .doc(sessionId)
          .collection('counts')
          .orderBy('medicineName')
          .get();
      return snap.docs.map(_toLine).toList();
    } on Exception catch (e) {
      throw StockHistoryException('Could not load this session: $e');
    }
  }

  StockSessionSummary _toSummary(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return StockSessionSummary(
      id: doc.id,
      date: _readDate(data['sessionDate']),
      recordedBy: (data['createdBy'] as String?) ?? '',
      itemCount: (data['itemCount'] as num?)?.toInt() ?? 0,
      discrepancyCount: (data['discrepancyCount'] as num?)?.toInt() ?? 0,
    );
  }

  StockSessionLine _toLine(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return StockSessionLine(
      medicineName: (data['medicineName'] as String?) ?? '',
      expectedQuantity: (data['expectedQuantity'] as num?)?.toInt() ?? 0,
      countedQuantity: (data['countedQuantity'] as num?)?.toInt() ?? 0,
    );
  }

  /// A server timestamp is null for the moment between writing and the server
  /// filling it in, so fall back rather than crashing the list.
  static DateTime _readDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
