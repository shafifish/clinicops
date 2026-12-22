import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../data.dart';
import '../domain/stock/stock_history_repository.dart';
import '../domain/stock/stock_session.dart';
import '../widgets/app_nav.dart';

/// UI-03 Stock Counting. Count tab = FR1 to FR3, History tab = FR4.
class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  StockHistoryFilter _historyFilter = StockHistoryFilter.all;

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

  // ------------------------------------------------------------ Count tab
  Widget _buildCountTab() {
    final session = AppData.currentSession;
    final colors = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Session: ${session.date}'),
            OutlinedButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Import not available in the prototype'),
                ),
              ),
              child: const Text('Import expected'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              flex: 4,
              child: Text(
                'Medicine',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(
              width: 64,
              child: Text(
                'Count',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(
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
                style: const TextStyle(fontWeight: FontWeight.bold),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        const Divider(),
        for (final line in session.lines) _CountRow(line: line, onChanged: _refresh),
        const Divider(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Chip(
              label: Text('${session.discrepancies} discrepancies'),
              backgroundColor: session.discrepancies > 0
                  ? colors.errorContainer
                  : colors.surfaceContainerHighest,
            ),
            Text('${session.itemsCounted} of ${session.lines.length} items'),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _toast('Draft saved'),
                child: const Text('Save draft'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () => _toast('Count finished'),
                child: const Text('Finish count'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _refresh() => setState(() {});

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
                for (final f in StockHistoryFilter.values)
                  ChoiceChip(
                    label: Text(f.label),
                    selected: _historyFilter == f,
                    onSelected: (_) => setState(() => _historyFilter = f),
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

  Widget _historyMessage(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text(text, textAlign: TextAlign.center)),
      );

  Widget _historyCard(StockSessionSummary session) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(_formatDate(session.date)),
        subtitle: Text('Started by ${_recordedBy(session)} - '
            '${session.itemCount} items counted'),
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

  static String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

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
    final diff = line.difference;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(line.medicineName)),
          SizedBox(width: 56, child: Text('${line.countedQuantity}')),
          SizedBox(width: 56, child: Text('${line.expectedQuantity}')),
          SizedBox(
            width: 56,
            // The label goes to screen readers as well as the number, so the
            // result is not carried by weight or colour alone.
            child: Semantics(
              label: '${line.statusLabel}'
                  '${line.isDiscrepancy ? ' by ${diff.abs()}' : ''}',
              child: Text(
                diff > 0 ? '+$diff' : '$diff',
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

class _CountRow extends StatelessWidget {
  const _CountRow({required this.line, required this.onChanged});

  final CountLine line;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final diff = line.difference;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text(line.medicine)),
          SizedBox(
            width: 64,
            child: TextFormField(
              initialValue: line.counted?.toString() ?? '',
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
              ),
              onChanged: (value) {
                line.counted = int.tryParse(value);
                onChanged();
              },
            ),
          ),
          SizedBox(width: 44, child: Center(child: Text('${line.expected}'))),
          SizedBox(
            width: 44,
            child: Text(
              diff == null ? '-' : (diff > 0 ? '+$diff' : '$diff'),
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: diff != null && diff != 0
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
