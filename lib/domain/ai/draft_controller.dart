import 'dart:async';

import '../../services/ai_service.dart';
import '../report/report.dart';
import 'ai_draft.dart';
import 'ai_payload_builder.dart';
import 'ai_quota.dart';
import 'reply_checker.dart';

enum DraftOutcome { created, noRecords, limitReached, serviceFailed, invalidReply }

class DraftResult {
  const DraftResult(this.outcome, {this.draft, this.problems = const []});
  final DraftOutcome outcome;
  final AiDraft? draft;
  final List<String> problems;
}

/// FR11/FR12 flow: build payload -> quota -> AI service -> reply check.
/// It never writes to a repository, so generate, regenerate and discard can
/// never create a final report (NFR5).
class DraftController {
  DraftController({
    required this.service,
    required this.quota,
    required this.userId,
    required this.newId,
    required this.today,
    this.builder = const AiPayloadBuilder(),
    this.checker = const ReplyChecker(),
    this.timeout = const Duration(seconds: 30), // NFR11
  });

  final AiService service;
  final AiQuota quota;
  final String userId;
  final String Function() newId;
  final DateTime Function() today;
  final AiPayloadBuilder builder;
  final ReplyChecker checker;
  final Duration timeout;

  AiDraft? current;

  /// Used for the first draft and for Regenerate (same call, one more
  /// request against the daily limit).
  Future<DraftResult> requestDraft({
    required ReportKind kind,
    required DateTime date,
    required AiLanguage language,
    List<Map<String, Object?>> stock = const [],
    List<Map<String, Object?>> activities = const [],
    List<Map<String, Object?>> tasks = const [],
    String? note,
  }) async {
    final payload = builder.build(
      kind: kind,
      date: date,
      language: language,
      stock: stock,
      activities: activities,
      tasks: tasks,
      note: note,
    );
    if (payload.isEmpty) return const DraftResult(DraftOutcome.noRecords);

    // The request is reserved first and given back if no usable draft comes
    // out, so only successful drafts count towards the daily limit.
    final day = today();
    if (!quota.tryConsume(userId, day)) {
      return const DraftResult(DraftOutcome.limitReached);
    }

    final String reply;
    try {
      reply = await service.generate(payload).timeout(timeout);
    } on TimeoutException {
      quota.release(userId, day);
      return const DraftResult(DraftOutcome.serviceFailed,
          problems: ['Timed out']);
    } catch (e) {
      quota.release(userId, day);
      return DraftResult(DraftOutcome.serviceFailed, problems: ['$e']);
    }

    final verdict = checker.check(reply, payload);
    if (!verdict.isOk) {
      quota.release(userId, day);
      return DraftResult(DraftOutcome.invalidReply, problems: verdict.problems);
    }

    final draft = AiDraft(
      id: newId(),
      kind: kind,
      date: date,
      language: language,
      text: reply.trim(),
    );
    current = draft;
    return DraftResult(DraftOutcome.created, draft: draft);
  }

  /// Throws the draft away. Nothing was stored, so nothing else to undo.
  void discard() => current = null;
}
