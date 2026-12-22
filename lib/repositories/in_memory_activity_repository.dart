import '../domain/activity/activity.dart';
import '../domain/activity/activity_repository.dart';

/// Stand-in until Firestore is wired in. Also used by tests.
class InMemoryActivityRepository implements ActivityRepository {
  InMemoryActivityRepository([Iterable<Activity> initial = const []]) {
    for (final a in initial) {
      _byId[a.id] = a;
    }
  }

  final Map<String, Activity> _byId = {};

  /// Tests set these to simulate failures.
  bool failNextList = false;
  bool failNextAdd = false;
  int addCalls = 0;

  @override
  Future<List<Activity>> listForDay(DateTime day) async {
    if (failNextList) {
      failNextList = false;
      throw ActivityRepositoryException('Could not load activities');
    }
    final wanted = DateTime(day.year, day.month, day.day);
    final found = _byId.values.where((a) => a.day == wanted).toList();
    found.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return found;
  }

  @override
  Future<void> add(Activity activity) async {
    addCalls++;
    if (failNextAdd) {
      failNextAdd = false;
      throw ActivityRepositoryException('Could not save activity');
    }
    _byId[activity.id] = activity; // same id overwrites, never duplicates
  }
}
