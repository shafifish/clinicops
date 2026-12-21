/// Client-side mirror of the daily AI limit (NFR13, FR-SUS-02): 20 requests
/// per user per day. The Cloud Function must enforce the real limit; this
/// only avoids pointless calls. Regenerate counts as a request.
class AiQuota {
  AiQuota({this.dailyLimit = 20, Map<String, int>? seed})
      : _used = {...?seed};

  final int dailyLimit;
  final Map<String, int> _used;

  String _key(String userId, DateTime day) =>
      '$userId|${day.year}-${day.month}-${day.day}';

  int used(String userId, DateTime day) {
    final n = _used[_key(userId, day)] ?? 0;
    return n > dailyLimit ? dailyLimit : n;
  }

  bool canRequest(String userId, DateTime day) =>
      used(userId, day) < dailyLimit;

  /// Returns true and counts one request, or false when the limit is reached.
  /// The counter never goes above [dailyLimit].
  bool tryConsume(String userId, DateTime day) {
    if (!canRequest(userId, day)) return false;
    _used[_key(userId, day)] = used(userId, day) + 1;
    return true;
  }
}
