import '../ai/ai_draft.dart';
import 'report.dart';
import 'report_repository.dart';

enum ApprovalOutcome {
  approved,
  alreadyApproved,
  emptyContent,
  notConfirmed,
  missingApprover,
  saveFailed,
}

class ApprovalResult {
  const ApprovalResult(this.outcome, [this.report]);
  final ApprovalOutcome outcome;
  final Report? report;
}

/// FR13: the only place an AI draft becomes a final Report.
class ApprovalService {
  ApprovalService(this.repository);

  final ReportRepository repository;
  final Map<String, Report> _approved = {}; // draft id -> final report
  final Set<String> _inFlight = {};

  /// [finalText] is the staff member's edited text. [confirmed] is the
  /// "I checked this" confirmation step (WT-10).
  Future<ApprovalResult> approve({
    required AiDraft draft,
    required String finalText,
    required String approverName,
    required bool confirmed,
    required DateTime now,
  }) async {
    if (_approved.containsKey(draft.id)) {
      return ApprovalResult(
        ApprovalOutcome.alreadyApproved,
        _approved[draft.id],
      );
    }
    if (_inFlight.contains(draft.id)) {
      return const ApprovalResult(ApprovalOutcome.alreadyApproved);
    }
    if (!confirmed) return const ApprovalResult(ApprovalOutcome.notConfirmed);
    if (finalText.trim().isEmpty) {
      return const ApprovalResult(ApprovalOutcome.emptyContent);
    }

    final approver = approverName.trim();
    if (approver.isEmpty) {
      return const ApprovalResult(ApprovalOutcome.missingApprover);
    }

    _inFlight.add(draft.id);
    final report = Report(
      id: 'rpt-${draft.id}',
      kind: draft.kind,
      date: draft.date,
      type: ReportType.aiAssisted,
      status: ReportStatus.approved,
      body: finalText.trim(),
      approvedBy: approver,
      approvedAt: now,
    );
    try {
      await repository.saveApproved(report);
    } catch (_) {
      // FR13 AC3: a failed save leaves the draft unapproved; staff can retry.
      _inFlight.remove(draft.id);
      return const ApprovalResult(ApprovalOutcome.saveFailed);
    }
    _inFlight.remove(draft.id);
    _approved[draft.id] = report;
    return ApprovalResult(ApprovalOutcome.approved, report);
  }
}
