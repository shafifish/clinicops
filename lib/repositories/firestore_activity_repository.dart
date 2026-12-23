import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/activity/activity.dart';
import '../domain/activity/activity_repository.dart';

/// FR5 daily activity storage on Firestore.
///
/// Field names follow the SDS data dictionary: userId, activityDate,
/// activityType, activityDescription, time, notes, recordedAt.
class FirestoreActivityRepository implements ActivityRepository {
  FirestoreActivityRepository({
    FirebaseFirestore? firestore,
    required String Function() currentUserId,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _uid = currentUserId;

  final FirebaseFirestore _db;
  final String Function() _uid;

  CollectionReference<Map<String, dynamic>> get _activities =>
      _db.collection('activities');

  @override
  Future<List<Activity>> listForDay(DateTime day) async {
    try {
      final start = DateTime(day.year, day.month, day.day);
      final end = start.add(const Duration(days: 1));
      // One range filter on a single field needs no composite index.
      final snap = await _activities
          .where('activityDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(start),
              isLessThan: Timestamp.fromDate(end))
          .get();
      final found =
          snap.docs.map((d) => activityFromMap(d.id, d.data())).toList();
      // Newest recording first, done in Dart to avoid a second index.
      found.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      return found;
    } on Exception catch (e) {
      throw ActivityRepositoryException('Could not load activities: $e');
    }
  }

  @override
  Future<void> add(Activity activity) async {
    try {
      await _activities.doc(activity.id).set({
        ...activityToMap(activity),
        'userId': _uid(),
        'recordedAt': FieldValue.serverTimestamp(),
      });
    } on Exception catch (e) {
      throw ActivityRepositoryException('Could not save the activity: $e');
    }
  }
}

/// Mapping kept as plain functions on a Map so it can be tested without a
/// Firestore instance.
Activity activityFromMap(String id, Map<String, Object?> data) {
  return Activity(
    id: id,
    date: activityDateFromValue(data['activityDate']),
    type: (data['activityType'] as String?) ?? '',
    description: (data['activityDescription'] as String?) ?? '',
    author: (data['author'] as String?) ?? '',
    recordedAt: activityDateFromValue(data['recordedAt']),
    time: data['time'] as String?,
    notes: data['notes'] as String?,
  );
}

Map<String, Object?> activityToMap(Activity activity) {
  return {
    'activityDate': Timestamp.fromDate(activity.date),
    'activityType': activity.type,
    'activityDescription': activity.description,
    'author': activity.author,
    'time': activity.time,
    'notes': activity.notes,
  };
}

DateTime activityDateFromValue(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
