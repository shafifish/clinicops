
/// Report model for FR8 (generation), FR10 (history) and FR13 (approval).
library;

enum ReportKind { daily, handover }

enum ReportType { standard, aiAssisted }

enum ReportStatus { saved, approved }

class Report {
  const Report({
    required this.id,
    required this.kind,
    required this.date,
    required this.type,
    required this.status,
    required this.body,
    this.reportingPeriod,
    this.createdBy,
    this.approvedBy,
    this.approvedAt,
  });

  final String id;
  final ReportKind kind;

  /// The day the report is about.
  final DateTime date;

  /// The period covered by the report.
  final String? reportingPeriod;

  final ReportType type;
  final ReportStatus status;
  final String body;

  /// ID of the staff member who created the report.
  final String? createdBy;

  /// Name of the staff member who approved an AI-assisted report.
  final String? approvedBy;
  final DateTime? approvedAt;

  String get title =>
      kind == ReportKind.daily ? 'Daily report' : 'Handover note';

  String get typeLabel =>
      type == ReportType.aiAssisted ? 'AI-assisted' : 'Standard';

  String get statusLabel =>
      status == ReportStatus.approved ? 'Approved' : 'Saved';
}
