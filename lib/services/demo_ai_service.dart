import '../domain/ai/ai_draft.dart';
import '../domain/ai/ai_payload.dart';
import '../domain/ai/reply_checker.dart';
import '../domain/report/report.dart';
import 'ai_service.dart';

/// Offline stand-in for the Cloud Function, used until the app is connected
/// to Firebase. It only re-arranges the records it is given: it adds no
/// facts and no numbers, so its text passes the same ReplyChecker as a real
/// AI reply. It is NOT an AI and must not be described as one in the report.
class DemoAiService implements AiService {
  const DemoAiService({this.delay = const Duration(milliseconds: 600)});

  final Duration delay;

  @override
  Future<String> generate(AiPayload payload) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final malay = payload.language == AiLanguage.bahasaMalaysia;
    final h = ReplyChecker.headings[payload.language]!;
    final out = <String>[];

    void section(String heading, List<String> lines) {
      if (lines.isEmpty) return;
      out.add(heading);
      out.addAll(lines);
      out.add('');
    }

    final isDaily = payload.kind == ReportKind.daily;
    final String title;
    if (isDaily) {
      title = malay ? 'Laporan harian' : 'Daily report';
    } else {
      title = malay ? 'Nota serah tugas' : 'Handover note';
    }
    out.add('$title ${AiPayload.dateText(payload.date)}');
    out.add('');

    if (isDaily) {
      section(h['stock']!, [for (final r in payload.stock) _stockLine(r, malay)]);
      section(h['activities']!, [
        for (final r in payload.activities)
          '${r['time'] ?? ''} ${r['type'] ?? ''}: ${r['description'] ?? ''}',
      ]);
      section(h['tasks']!, [for (final r in payload.tasks) _taskLine(r, malay)]);
    } else {
      section(h['tasks']!, [for (final r in payload.tasks) _taskLine(r, malay)]);
      section(
        h['discrepancies']!,
        [for (final r in payload.stock) _stockLine(r, malay)],
      );
      final note = payload.note;
      if (note != null && note.trim().isNotEmpty) {
        section(malay ? 'Nota' : 'Notes', [note.trim()]);
      }
    }
    return out.join('\n').trim();
  }

  String _stockLine(Map<String, Object?> r, bool malay) {
    final expected = malay ? 'dijangka' : 'expected';
    final counted = malay ? 'dikira' : 'counted';
    final difference = malay ? 'perbezaan' : 'difference';
    final parts = <String>[
      if (r['expected'] != null) '$expected ${r['expected']}',
      if (r['counted'] != null) '$counted ${r['counted']}',
      if (r['difference'] != null) '$difference ${r['difference']}',
    ];
    return '${r['medicine'] ?? ''}: ${parts.join(', ')}';
  }

  String _taskLine(Map<String, Object?> r, bool malay) {
    final due = malay ? 'tarikh akhir' : 'due';
    final parts = <String>[
      if (r['status'] != null) '${r['status']}',
      if (r['due'] != null) '$due ${r['due']}',
      if (r['priority'] != null) '${r['priority']}',
    ];
    return '${r['title'] ?? ''} (${parts.join(', ')})';
  }
}
