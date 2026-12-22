import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_services.dart';
import '../domain/ai/ai_draft.dart';
import '../domain/ai/draft_controller.dart';
import '../domain/report/approval_service.dart';
import '../domain/report/report.dart';

/// What the review screen needs to ask for a draft. Reports and Handover
/// build one and pass it as the route argument.
class AiReviewArgs {
  const AiReviewArgs({
    required this.title,
    required this.kind,
    required this.date,
    this.stock = const [],
    this.activities = const [],
    this.tasks = const [],
    this.note,
  });

  final String title;
  final ReportKind kind;
  final DateTime date;
  final List<Map<String, Object?>> stock;
  final List<Map<String, Object?>> activities;
  final List<Map<String, Object?>> tasks;
  final String? note;
}

/// UI-07 AI Review (FR11 drafting, FR12 language, FR13 approval).
///
/// The draft only lives in this screen. It becomes a report only when staff
/// tick the check box and tap Approve (NFR5, constraint C7).
class AiReviewScreen extends StatefulWidget {
  const AiReviewScreen({super.key});

  @override
  State<AiReviewScreen> createState() => _AiReviewScreenState();
}

class _AiReviewScreenState extends State<AiReviewScreen> {
  final _text = TextEditingController();

  AiReviewArgs? _args;
  DraftController? _controller;
  AiDraft? _draft;
  AiLanguage _language = AiLanguage.english;
  bool _loading = false;
  bool _editing = false;
  bool _confirmed = false;
  bool _approving = false;
  bool _canRetry = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_args != null) return;
    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    if (routeArgs is! AiReviewArgs) {
      _error = 'Nothing to draft. Open this screen from Reports or Handover.';
      return;
    }
    final services = context.read<AppServices>();
    _args = routeArgs;
    _controller = DraftController(
      service: services.aiService,
      quota: services.quota,
      userId: services.userId,
      newId: () => DateTime.now().microsecondsSinceEpoch.toString(),
      today: DateTime.now,
    );
    _loading = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _request();
    });
  }

  @override
  void dispose() {
    _controller?.discard();
    _text.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    final args = _args;
    final controller = _controller;
    if (args == null || controller == null) return;
    final limit = context.read<AppServices>().quota.dailyLimit;

    setState(() {
      _loading = true;
      _error = null;
      _canRetry = false;
      _editing = false;
      _confirmed = false;
    });

    final result = await controller.requestDraft(
      kind: args.kind,
      date: args.date,
      language: _language,
      stock: args.stock,
      activities: args.activities,
      tasks: args.tasks,
      note: args.note,
    );
    if (!mounted) return;

    setState(() {
      _loading = false;
      switch (result.outcome) {
        case DraftOutcome.created:
          _draft = result.draft;
          _text.text = result.draft?.text ?? '';
        case DraftOutcome.noRecords:
          _error = 'There are no records to summarise. Add stock counts, '
              'activities or tasks first.';
        case DraftOutcome.limitReached:
          _error = 'You have used all $limit AI requests for today. '
              'Try again tomorrow.';
        case DraftOutcome.serviceFailed:
          _error = _serviceMessage(result.problems);
          _canRetry = true;
        case DraftOutcome.invalidReply:
          _error = 'The AI reply could not be used because it did not match '
              'the records. Try again.';
          _canRetry = true;
      }
    });
  }

  String _serviceMessage(List<String> problems) {
    const prefix = 'AiServiceException: ';
    if (problems.isNotEmpty && problems.first.startsWith(prefix)) {
      return problems.first.substring(prefix.length);
    }
    return 'The AI service could not be reached. Check the connection and '
        'try again.';
  }

  Future<void> _askRegenerate() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Regenerate draft?'),
        content: const Text(
          'This replaces the current draft, including any edits, and counts '
          'as another AI request today.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Regenerate'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _request();
  }

  Future<void> _approve() async {
    final draft = _draft;
    if (draft == null) return;
    final services = context.read<AppServices>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _approving = true);
    final result = await services.approvals.approve(
  draft: draft,
  finalText: _text.text,
  approverName: services.approverName,
  confirmed: _confirmed,
  now: DateTime.now(),
  createdBy: services.userId,
);
    if (!mounted) return;
    setState(() => _approving = false);

    final String message;
    switch (result.outcome) {
      case ApprovalOutcome.approved:
        final title = _args?.title ?? 'Report';
        navigator.pop(result.report?.body ?? _text.text);
        messenger.showSnackBar(
          SnackBar(content: Text('$title approved and saved')),
        );
        return;
      case ApprovalOutcome.alreadyApproved:
        message = 'This draft was already approved.';
      case ApprovalOutcome.emptyContent:
        message = 'The report is empty. Write something before approving.';
      case ApprovalOutcome.notConfirmed:
        message = 'Tick the box to confirm you checked the draft.';
      case ApprovalOutcome.missingApprover:
        message = 'Your name is missing, so the report cannot be approved.';
      case ApprovalOutcome.saveFailed:
        message = 'Could not save the report. The draft is kept. Try again.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final draft = _draft;
    final busy = _loading || _approving;
    final canApprove = draft != null && _confirmed && !busy;

    return Scaffold(
      appBar: AppBar(title: Text(_args?.title ?? 'AI Review')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: colors.onSecondaryContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AiDraft.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Check every figure against the records before '
                            'approving. Nothing is saved until you approve.',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Language'),
                  SegmentedButton<AiLanguage>(
                    segments: const [
                      ButtonSegment(
                        value: AiLanguage.english,
                        label: Text('English'),
                      ),
                      ButtonSegment(
                        value: AiLanguage.bahasaMalaysia,
                        label: Text('B. Malaysia'),
                      ),
                    ],
                    selected: {_language},
                    onSelectionChanged: busy
                        ? null
                        : (selection) =>
                            setState(() => _language = selection.first),
                  ),
                ],
              ),
              if (draft != null && draft.language != _language)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Tap Regenerate to write the draft in the new language.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              if (_loading) ...[
                const SizedBox(height: 24),
                const Center(child: CircularProgressIndicator()),
                const SizedBox(height: 12),
                const Center(child: Text('Generating draft...')),
                const SizedBox(height: 24),
              ] else ...[
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
                if (draft == null && _canRetry)
                  Center(
                    child: FilledButton(
                      onPressed: _request,
                      child: const Text('Try again'),
                    ),
                  ),
              ],
              if (draft != null && !_loading) ...[
                Text(
                  _editing ? 'Draft (editing)' : 'Draft',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _text,
                  readOnly: !_editing,
                  maxLines: 12,
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _confirmed,
                  title: const Text(
                    'I have checked this draft against the records.',
                  ),
                  onChanged: busy
                      ? null
                      : (v) => setState(() => _confirmed = v ?? false),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : _askRegenerate,
                        child: const Text('Regenerate'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => setState(() => _editing = !_editing),
                        child: Text(_editing ? 'Done' : 'Edit'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: canApprove ? _approve : null,
                        child: const Text('Approve'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Going back discards the draft. Nothing is stored until '
                'Approve is tapped (NFR5, constraint C7).',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
