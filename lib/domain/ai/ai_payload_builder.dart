import '../report/report.dart';
import 'ai_draft.dart';
import 'ai_payload.dart';

/// Builds the AI payload from plain records using an allow-list (UT-20).
///
/// Teammates convert their own data (stock sessions, activities, tasks) into
/// `Map<String, Object?>` rows with AT LEAST the keys below. Any other key
/// (author, assignee, email, uid, ...) is dropped here.
class AiPayloadBuilder {
  const AiPayloadBuilder();

  static const stockKeys = ['medicine', 'expected', 'counted', 'difference'];
  static const activityKeys = ['time', 'type', 'description'];
  static const taskKeys = ['title', 'status', 'due', 'priority'];

  /// Longest text sent per field (keeps requests small, FR-SUS-02).
  static const maxTextLength = 500;

  AiPayload build({
    required ReportKind kind,
    required DateTime date,
    required AiLanguage language,
    List<Map<String, Object?>> stock = const [],
    List<Map<String, Object?>> activities = const [],
    List<Map<String, Object?>> tasks = const [],
    String? note,
  }) {
    return AiPayload(
      kind: kind,
      date: date,
      language: language,
      stock: _pick(stock, stockKeys),
      activities: _pick(activities, activityKeys),
      tasks: _pick(tasks, taskKeys),
      note: note == null ? null : _clip(note),
    );
  }

  List<Map<String, Object?>> _pick(
    List<Map<String, Object?>> rows,
    List<String> allowed,
  ) {
    return [
      for (final row in rows)
        {
          for (final key in allowed)
            if (row.containsKey(key)) key: _clean(row[key]),
        },
    ];
  }

  Object? _clean(Object? v) {
    if (v == null || v is num || v is bool) return v;
    if (v is DateTime) return AiPayload.dateText(v);
    return _clip(v.toString());
  }

  String _clip(String s) =>
      s.length <= maxTextLength ? s : s.substring(0, maxTextLength);
}
