/// Report model for FR10 (history) and FR13 (approval). Plain Dart, no Flutter.
library;

enum ReportKind { daily, handover }

/// SRS v2.1: a report is either Standard (written by staff) or AI-assisted.
enum ReportType { standard, aiAssisted }

/// SRS v2.1: Saved (kept, not approved) or Approved (final).
enum ReportStatus { saved, approved }

class Report {
  const Report({
    required this.id,
    required this.kind,
    required this.date,
    required this.type,
    required this.status,
    required this.body,
    this.approvedBy,
    this.approvedAt,
  });

  final String id;
  final ReportKind kind;

  /// The day the report is about (time of day ignored).
  final DateTime date;
  final ReportType type;
  final ReportStatus status;
  final String body;
  final String? approvedBy;
  final DateTime? approvedAt;

  String get title => kind == ReportKind.daily ? 'Daily report' : 'Handover note';

  String get typeLabel => type == ReportType.aiAssisted ? 'AI-assisted' : 'Standard';

  String get statusLabel => status == ReportStatus.approved ? 'Approved' : 'Saved';
}
