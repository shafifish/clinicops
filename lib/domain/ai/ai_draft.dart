import '../report/report.dart';

enum AiLanguage {
  english('en'),
  bahasaMalaysia('ms');

  const AiLanguage(this.code);
  final String code;
}

/// An unapproved AI draft. It lives in memory only; it is never a Report
/// until ApprovalService.approve succeeds (NFR5, constraint C7).
class AiDraft {
  const AiDraft({
    required this.id,
    required this.kind,
    required this.date,
    required this.language,
    required this.text,
  });

  final String id;
  final ReportKind kind;
  final DateTime date;
  final AiLanguage language;
  final String text;

  /// WT-09: this exact label must be visible on every draft.
  static const String label = 'AI-generated draft: not final';
}
