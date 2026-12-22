
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../domain/stock/stock_history_repository.dart';
import '../domain/stock/stock_session.dart';
import '../models/stock_models.dart';
import '../services/expected_stock_import_service.dart';
import '../services/stock_service.dart';
import '../widgets/app_nav.dart';

/// UI-03 Stock Counting.
/// Count tab = FR1 to FR3.
/// History tab reads saved sessions through the FR4 repository.
class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  StockHistoryFilter _historyFilter = StockHistoryFilter.all;

  final StockService _stockService = StockService();
  final ExpectedStockImportService _importService =
      ExpectedStockImportService();

  late Future<String> _sessionFuture;

  final Map<String, TextEditingController> _controllers = {};
  List<ExpectedItem> _latestExpected = [];

  bool _busy = false;

  User? get _user => FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _loadSession();
  }

  Future<String> _loadSession() async {
    final user = _user;

    if (user == null) {
      throw StateError('Please sign in before counting stock.');
    }

    return _stockService.getOrCreateDraft(user.uid);
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Stock Counting'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Count'), Tab(text: 'History')],
          ),
        ),
        bottomNavigationBar: const AppNav(current: 1),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: TabBarView(
              children: [_buildCountTab(), _buildHistoryTab()],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // Count tab (FR1, FR2, FR3)

  Widget _buildCountTab() {
    return FutureBuilder<String>(
      future: _sessionFuture,
      builder: (context, sessionSnapshot) {
        if (sessionSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (sessionSnapshot.hasError) {
          return _errorMessage(
            'Unable to load stock session: ${sessionSnapshot.error}',
          );
        }

        final sessionId = sessionSnapshot.data!;

        return StreamBuilder<List<ExpectedItem>>(
          stream: _stockService.watchExpected(),
          builder: (context, expectedSnapshot) {
            if (expectedSnapshot.connectionState ==
                ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (expectedSnapshot.hasError) {
              return _errorMessage(
                'Unable to load expected stock: '
                '${expectedSnapshot.error}',
              );
            }

            final expectedItems = expectedSnapshot.data ?? [];
            _latestExpected = expectedItems;

            return StreamBuilder<List<CountEntry>>(
              stream: _stockService.watchCounts(sessionId),
              builder: (context, countSnapshot) {
                if (countSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (countSnapshot.hasError) {
                  return _errorMessage(
                    'Unable to load saved counts: '
                    '${countSnapshot.error}',
                  );
                }

                final savedCounts = countSnapshot.data ?? [];

                // Restore saved values when reopening a draft.
                for (final entry in savedCounts) {
                  final controller = _controllers.putIfAbsent(
                    entry.id,
                    () => TextEditingController(),
                  );

                  if (controller.text.isEmpty) {
                    controller.text =
                        entry.countedQuantity.toString();
                  }
                }

                return _buildCountContent(
                  sessionId,
                  expectedItems,
                  savedCounts,
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildCountContent(
    String sessionId,
    List<ExpectedItem> expectedItems,
    List<CountEntry> savedCounts,
  ) {
    final colors = Theme.of(context).colorScheme;

    final counted = <String, CountEntry>{
      for (final entry in savedCounts) entry.id: entry,
    };

    final discrepancyCount = savedCounts
        .where((entry) => entry.difference != 0)
        .length;

    final countedItems = savedCounts.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Current stock session'),
            OutlinedButton(
              onPressed: _busy ? null : _importExpected,
              child: const Text('Import expected'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        Row(
          children: const [
            Expanded(
              flex: 4,
              child: Text(
                'Medicine',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(
              width: 64,
              child: Text(
                'Count',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(
              width: 44,
              child: Text(
                'Exp.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(
              width: 44,
              child: Text(
                'Diff',
                textAlign: TextAlign.end,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),

        const Divider(),

        if (expectedItems.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No expected stock available. '
                'Import an Excel file to get started.',
                textAlign: TextAlign.center,
              ),
            ),
          ),

        for (final item in expectedItems)
          _buildCountRow(item, counted[item.id]),

        const Divider(),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Chip(
              label: Text('$discrepancyCount discrepancies'),
              backgroundColor: discrepancyCount > 0
                  ? colors.errorContainer
                  : colors.surfaceContainerHighest,
            ),
            Text('$countedItems of ${expectedItems.length} items'),
          ],
        ),

        const SizedBox(height: 16),

        if (_busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(),
          ),

        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _saveDraft(sessionId),
                child: const Text('Save draft'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _busy || expectedItems.isEmpty
                    ? null
                    : () => _finishCount(sessionId),
                child: const Text('Finish count'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCountRow(
    ExpectedItem item,
    CountEntry? savedEntry,
  ) {
    final controller = _controllers.putIfAbsent(
      item.id,
      () => TextEditingController(
        text: savedEntry?.countedQuantity.toString() ?? '',
      ),
    );

    final quantity = int.tryParse(controller.text);
    final difference =
        quantity == null ? null : quantity - item.expectedQuantity;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text(item.medicineName)),
          SizedBox(
            width: 64,
            child: TextFormField(
              controller: controller,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            width: 44,
            child: Center(
              child: Text('${item.expectedQuantity}'),
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              difference == null
                  ? '-'
                  : (difference > 0 ? '+$difference' : '$difference'),
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: difference != null && difference != 0
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // Excel import (FR2)

  Future<void> _importExpected() async {
    final user = _user;

    if (user == null) {
      _toast('Please sign in first.');
      return;
    }

    setState(() => _busy = true);

    try {
      final picked = await _importService.pickAndParseFile();

      if (!mounted) return;

      if (picked == null) {
        return;
      }

      final result = picked.result;

      if (!result.ok) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Import validation failed'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final error in result.errors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(error),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          ),
        );

        return;
      }

      await _stockService.importExpected(
        result.rows,
        user.uid,
        picked.fileName,
      );

      if (!mounted) return;

      _toast('${result.rows.length} items imported successfully.');
    } catch (error) {
      if (mounted) {
        _toast('Import failed: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ------------------------------------------------------------
  // Save draft (FR1)

  Future<void> _saveDraft(String sessionId) async {
    await _saveCounts(sessionId);

    if (!mounted) return;

    _toast('Draft saved successfully.');
  }

  Future<void> _saveCounts(String sessionId) async {
    final user = _user;

    if (user == null) {
      throw StateError('Please sign in first.');
    }

    for (final item in _latestExpected) {
      final controller = _controllers[item.id];

      if (controller == null || controller.text.trim().isEmpty) {
        continue;
      }

      final quantity = int.tryParse(controller.text.trim());

      if (quantity == null || quantity < 0) {
        throw FormatException(
          'Invalid count for ${item.medicineName}. '
          'Enter a whole number of 0 or more.',
        );
      }
    }

    setState(() => _busy = true);

    try {
      for (final item in _latestExpected) {
        final controller = _controllers[item.id];

        if (controller == null || controller.text.trim().isEmpty) {
          continue;
        }

        final quantity = int.parse(controller.text.trim());

        await _stockService.saveCount(
          sessionId,
          item,
          quantity,
          user.uid,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _finishCount(String sessionId) async {
    setState(() => _busy = true);

    try {
      await _saveCounts(sessionId);

      final result =
          await _stockService.finishSession(sessionId);

      if (!mounted) return;

      _toast(
        'Count finished: ${result.items} items, '
        '${result.discrepancies} discrepancies.',
      );

      setState(() {
        _controllers.clear();
        _sessionFuture = _loadSession();
      });
    } catch (error) {
      if (mounted) {
        _toast('Unable to finish count: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ------------------------------------------------------------
  // Helpers

  Widget _errorMessage(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------- History tab
  /// FR4. Reads saved sessions through AppServices.stockHistory, so the
  /// in-memory demo source and Firestore both work without changing this.
  Widget _buildHistoryTab() {
    return StreamBuilder<StockHistoryPage>(
      stream: AppServices.instance.stockHistory.watchSessions(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _historyMessage(
            'Could not load the stock-count history. Check your connection '
            'and try again.',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final page = snapshot.data!;
        final all = page.sessions;
        final sessions = applyFilter(all, _historyFilter);

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // FR4 offline exception: cached sessions stay readable, but the
            // staff member is told the list may be out of date.
            if (page.fromCache) const _OfflineBanner(),
            Wrap(
              spacing: 8,
              children: [
                for (final filter in StockHistoryFilter.values)
                  ChoiceChip(
                    label: Text(filter.label),
                    selected: _historyFilter == filter,
                    onSelected: (_) => setState(() => _historyFilter = filter),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (all.isEmpty)
              _historyMessage(
                'No stock counts saved yet. Finish a count on the Count tab '
                'and it will appear here.',
              )
            else if (sessions.isEmpty)
              _historyMessage('No sessions with discrepancies.')
            else
              for (final session in sessions) _historyCard(session),
            const SizedBox(height: 8),
            Text(
              'Read only. Tap a session to see counted, expected and '
              'difference.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _historyMessage(String message) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text(message, textAlign: TextAlign.center)),
      );

  Widget _historyCard(StockSessionSummary session) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(_formatDate(session.date)),
        subtitle: Text(
          'Started by ${_recordedBy(session)} - '
          '${session.itemCount} items counted',
        ),
        trailing: Text(
          session.discrepancySummary,
          style: const TextStyle(fontSize: 12),
        ),
        onTap: () => _openSession(session),
      ),
    );
  }

  String _recordedBy(StockSessionSummary session) => staffLabel(
        session.recordedBy,
        currentUid: AppServices.instance.userId,
      );

  static String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  void _openSession(StockSessionSummary session) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => FutureBuilder<List<StockSessionLine>>(
        future: AppServices.instance.stockHistory.linesFor(session.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Could not load this session.'),
            );
          }
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final lines = snapshot.data!;
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                _formatDate(session.date),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text('Session started by ${_recordedBy(session)}'),
              const Divider(height: 24),
              const Row(
                children: [
                  Expanded(child: Text('Medicine')),
                  SizedBox(width: 56, child: Text('Counted')),
                  SizedBox(width: 56, child: Text('Expected')),
                  SizedBox(
                    width: 56,
                    child: Text('Diff', textAlign: TextAlign.end),
                  ),
                ],
              ),
              const Divider(height: 16),
              if (lines.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('This session has no recorded counts.'),
                ),
              for (final line in lines) _LineRow(line: line),
            ],
          );
        },
      ),
    );
  }
}

/// Shown above the history when Firestore answered from its cache, which
/// is what happens with no connection (FR4 offline exception).
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: colors.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Offline. Showing saved sessions, which may be out of date.',
              style: TextStyle(
                fontSize: 12,
                color: colors.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One medicine in an opened session (FR4 criterion 2).
class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});

  final StockSessionLine line;

  @override
  Widget build(BuildContext context) {
    final difference = line.difference;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(line.medicineName)),
          SizedBox(width: 56, child: Text('${line.countedQuantity}')),
          SizedBox(width: 56, child: Text('${line.expectedQuantity}')),
          SizedBox(
            width: 56,
            child: Semantics(
              label: '${line.statusLabel}'
                  '${line.isDiscrepancy ? ' by ${difference.abs()}' : ''}',
              child: Text(
                difference > 0 ? '+$difference' : '$difference',
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontWeight:
                      line.isDiscrepancy ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
