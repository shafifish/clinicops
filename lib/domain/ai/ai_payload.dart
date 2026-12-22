import '../report/report.dart';
import 'ai_draft.dart';

/// Exactly what may be sent to the AI service (NFR12 privacy allow-list).
/// Staff names, emails and user IDs are never in here.
class AiPayload {
  AiPayload({
    required this.kind,
    required this.date,
    required this.language,
    required this.stock,
    required this.activities,
    required this.tasks,
    this.note,
  });

  final ReportKind kind;
  final DateTime date;
  final AiLanguage language;
  final List<Map<String, Object?>> stock;
  final List<Map<String, Object?>> activities;
  final List<Map<String, Object?>> tasks;
  final String? note;

  /// FR11/FR12: nothing to summarise -> no AI request is made.
  bool get isEmpty =>
      stock.isEmpty &&
      activities.isEmpty &&
      tasks.isEmpty &&
      (note == null || note!.trim().isEmpty);

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'date': dateText(date),
        'language': language.code,
        'stock': stock,
        'activities': activities,
        'tasks': tasks,
        if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
      };

  /// Every whole number found anywhere in the payload. The reply checker
  /// uses this to spot invented quantities and dates (NFR4).
  Set<int> numbersInPayload() {
    final found = <int>{};
    void scan(Object? v) {
      if (v is Map) {
        v.values.forEach(scan);
      } else if (v is List) {
        v.forEach(scan);
      } else if (v != null) {
        for (final m in RegExp(r'\d+').allMatches(v.toString())) {
          found.add(int.parse(m.group(0)!));
        }
      }
    }

    scan(toJson());
    return found;
  }

  static String dateText(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
