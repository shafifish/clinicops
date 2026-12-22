import '../report/report.dart';
import 'ai_draft.dart';
import 'ai_payload.dart';

class ReplyCheckResult {
  const ReplyCheckResult.ok() : problems = const [];
  const ReplyCheckResult.rejected(this.problems);

  final List<String> problems;
  bool get isOk => problems.isEmpty;
}

/// Checks an AI reply before it is shown (FR11/FR12 "invalid response ->
/// reject", NFR4). It does not prove the text is true; it catches empty
/// replies, missing sections and numbers that are not in the source records.
class ReplyChecker {
  const ReplyChecker();

  /// Headings the prompt must ask the AI to use. The Cloud Function prompt
  /// and this table must stay in step. [TO CONFIRM with the team]
  static const Map<AiLanguage, Map<String, String>> headings = {
    AiLanguage.english: {
      'stock': 'Stock',
      'activities': 'Activities',
      'tasks': 'Tasks',
      'discrepancies': 'Discrepancies',
    },
    AiLanguage.bahasaMalaysia: {
      'stock': 'Stok',
      'activities': 'Aktiviti',
      'tasks': 'Tugasan',
      'discrepancies': 'Percanggahan',
    },
  };

  ReplyCheckResult check(String reply, AiPayload payload) {
    final problems = <String>[];
    final text = reply.trim();
    if (text.isEmpty) {
      return const ReplyCheckResult.rejected(['Reply is empty']);
    }

    final h = headings[payload.language]!;
    final lower = text.toLowerCase();
    void need(String key, bool present) {
      if (present && !lower.contains(h[key]!.toLowerCase())) {
        problems.add('Missing section: ${h[key]}');
      }
    }

    if (payload.kind == ReportKind.daily) {
      need('stock', payload.stock.isNotEmpty);
      need('activities', payload.activities.isNotEmpty);
      need('tasks', payload.tasks.isNotEmpty);
    } else {
      need('tasks', payload.tasks.isNotEmpty);
      need('discrepancies', payload.stock.isNotEmpty);
    }

    final bad = unsupportedNumbers(text, payload);
    if (bad.isNotEmpty) {
      problems.add('Numbers not in the records: ${bad.join(', ')}');
    }
    return problems.isEmpty
        ? const ReplyCheckResult.ok()
        : ReplyCheckResult.rejected(problems);
  }

  /// Highest whole number a reply may use just for counting the records: the
  /// size of the LARGEST section (stock, activities or tasks), not the total.
  /// The total would let far too many invented quantities through (20 stock
  /// rows, 5 activities and 10 tasks would allow every number up to 35).
  /// The Cloud Function's rowCeiling() must give the same answer, or the app
  /// and the server will disagree about what is valid.
  static int rowCeiling(AiPayload payload) => [
        payload.stock.length,
        payload.activities.length,
        payload.tasks.length,
      ].reduce((a, b) => a > b ? a : b);

  /// Whole numbers in [reply] that do not appear in the payload.
  /// List markers like "1." at the start of a line are ignored. Counting the
  /// rows is allowed ("3 tasks are still open"), so every whole number from 0
  /// up to [rowCeiling] is accepted too.
  List<int> unsupportedNumbers(String reply, AiPayload payload) {
    final allowed = <int>{
      ...payload.numbersInPayload(),
      for (var n = 0; n <= rowCeiling(payload); n++) n,
    };
    final cleaned = reply.replaceAll(RegExp(r'^\s*\d+[.)]\s', multiLine: true), '');
    final bad = <int>[];
    for (final m in RegExp(r'\d+').allMatches(cleaned)) {
      final n = int.parse(m.group(0)!);
      if (!allowed.contains(n) && !bad.contains(n)) bad.add(n);
    }
    return bad;
  }
}
