import 'activity.dart';

class ActivityRepositoryException implements Exception {
  ActivityRepositoryException(this.message);
  final String message;
  @override
  String toString() => 'ActivityRepositoryException: $message';
}

/// The app depends on this interface only. A Firestore version comes later.
abstract class ActivityRepository {
  /// Activities for one day, newest first. Throws
  /// [ActivityRepositoryException] on failure.
  Future<List<Activity>> listForDay(DateTime day);

  /// Saves one activity. Saving the same id again must not create a second
  /// record. Throws [ActivityRepositoryException] on failure.
  Future<void> add(Activity activity);
}
