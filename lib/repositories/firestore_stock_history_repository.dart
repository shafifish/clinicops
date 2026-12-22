import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/stock/stock_history_repository.dart';
import '../domain/stock/stock_session.dart';

/// Reads the sessions StockService writes (FR1 to FR3) and turns them into
/// the plain FR4 history models.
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
  Stream<StockHistoryPage> watchSessions() {
    // Equality filter only, with the ordering done in Dart by newestFirst.
    // An orderBy here would need a composite index in Firestore, which the
    // team cannot deploy on the Spark plan setup (C9, A9).
    return _sessions
        .where('status', isEqualTo: 'finished')
        // includeMetadataChanges is needed for the offline banner. Without it
        // Firestore only emits when documents change, so moving between cache
        // and server with the same sessions would leave the banner stuck.
        .snapshots(includeMetadataChanges: true)
        .map(
          (snap) => StockHistoryPage(
            sessions: newestFirst(
              snap.docs.map((d) => stockSummaryFromMap(d.id, d.data())),
            ),
            // Firestore serves the cache when it cannot reach the server, so
            // this is the offline case in FR4's exceptions.
            fromCache: snap.metadata.isFromCache,
          ),
        )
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
      return snap.docs.map((d) => stockLineFromMap(d.data())).toList();
    } on Exception catch (e) {
      throw StockHistoryException('Could not load this session: $e');
    }
  }
}

/// Field mapping, kept as plain functions on a Map so it can be tested
/// without a Firestore instance or a fake Firestore package.
StockSessionSummary stockSummaryFromMap(String id, Map<String, Object?> data) {
  return StockSessionSummary(
    id: id,
    date: stockDateFromValue(data['sessionDate']),
    recordedBy: (data['createdBy'] as String?) ?? '',
    itemCount: (data['itemCount'] as num?)?.toInt() ?? 0,
    discrepancyCount: (data['discrepancyCount'] as num?)?.toInt() ?? 0,
  );
}

StockSessionLine stockLineFromMap(Map<String, Object?> data) {
  return StockSessionLine(
    medicineName: (data['medicineName'] as String?) ?? '',
    expectedQuantity: (data['expectedQuantity'] as num?)?.toInt() ?? 0,
    countedQuantity: (data['countedQuantity'] as num?)?.toInt() ?? 0,
  );
}

/// A server timestamp is null for the moment between writing and the server
/// filling it in, so fall back rather than crashing the list.
DateTime stockDateFromValue(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
