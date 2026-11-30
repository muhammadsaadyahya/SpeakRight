import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/home_screen.dart';
import '../../app/providers.dart';
import '../../core/db/session_repository.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../report/report_screen.dart';
import '../setup/setup_screen.dart';

/// Past interviews, newest first (PRD F6). Tap → the saved report (opens offline).
/// Unfinished interviews (app closed mid-way) still open: the report is built from the
/// answers that were saved (PRD US-3.6 AC4).
///
/// Deleting (owner 2026-11-30): long-press starts selecting, tap adds or removes more,
/// then Delete (with confirmation) removes their reports, answers and recordings.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _selected = <String>{};
  bool get _selecting => _selected.isNotEmpty;

  void _toggle(String id) => setState(() => _selected.contains(id) ? _selected.remove(id) : _selected.add(id));

  Future<void> _deleteSelected() async {
    final n = _selected.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete $n ${n == 1 ? 'interview' : 'interviews'}?'),
        content: const Text('Their reports, answers and recordings are removed from this phone. '
            'This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await deleteInterviews(ref, _selected.toList());
    if (!mounted) return;
    setState(_selected.clear);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(n == 1 ? 'Interview deleted.' : '$n interviews deleted.')));
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(historyProvider);
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_selected.clear); // back = cancel the selection
      },
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(historyProvider.future),
          child: history.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Center(child: Text("Couldn't load your history.")),
            data: (items) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                if (_selecting)
                  Row(children: [
                    IconButton(
                      tooltip: 'Cancel',
                      onPressed: () => setState(_selected.clear),
                      icon: const Icon(Icons.close_rounded),
                    ),
                    Expanded(child: Text('${_selected.length} selected', style: context.tt.titleLarge)),
                    TextButton(
                      onPressed: () => setState(() => _selected.addAll(items.map((h) => h.id))),
                      child: const Text('All'),
                    ),
                    FilledButton.icon(
                      onPressed: _deleteSelected,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete'),
                    ),
                  ])
                else ...[
                  Text('History', style: context.tt.headlineMedium),
                  const SizedBox(height: 4),
                  Text('Your past interviews. Reports open offline. Long-press to select and delete.',
                      style: context.tt.bodySmall),
                ],
                const SizedBox(height: 18),
                if (items.isEmpty) ...[
                  const SizedBox(height: 24),
                  const SizedBox(height: 170, child: Illustration('empty_history')),
                  const SizedBox(height: 16),
                  Text('No interviews yet', style: context.tt.titleLarge, textAlign: TextAlign.center),
                  const SizedBox(height: 6),
                  Text('Your reports will appear here after your first practice.',
                      style: context.tt.bodySmall, textAlign: TextAlign.center),
                ],
                for (final h in items) ...[
                  _HistoryTile(
                    h: h,
                    selecting: _selecting,
                    selected: _selected.contains(h.id),
                    onTap: _selecting
                        ? () => _toggle(h.id)
                        : () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => ReportScreen(sessionId: h.id)))
                            .then((_) => ref.invalidate(historyProvider)),
                    onLongPress: () => _toggle(h.id),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.h, required this.selecting, required this.selected,
      required this.onTap, required this.onLongPress});
  final SessionSummary h;
  final bool selecting, selected;
  final VoidCallback onTap, onLongPress;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onLongPress: onLongPress,
        child: SrCard(
          color: selected ? context.sr.primarySoft : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: onTap,
          child: Row(children: [
            if (selecting) ...[
              Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: selected ? context.cs.primary : context.sr.muted),
              const SizedBox(width: 10),
            ],
            _ScoreBadge(score: h.overall),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${roles[h.role] ?? h.role} · ${levels[h.level] ?? h.level}',
                    style: context.tt.titleSmall),
                const SizedBox(height: 3),
                Text('${relativeDay(h.createdAt)} · ${h.lengthMin} min · '
                    '${h.answers} ${h.answers == 1 ? 'answer' : 'answers'}',
                    style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (!h.completed)
              ScorePill(label: 'Unfinished', // app closed mid-interview
                  colors: (fg: context.sr.muted, bg: context.sr.surface2)),
            if (!selecting) ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: context.sr.muted),
            ],
          ]),
        ),
      );
}

/// Deletes interviews with their recordings (used by History and "Delete all history").
Future<void> deleteInterviews(WidgetRef ref, List<String> ids) async {
  final cleaner = await ref.read(recordingCleanerProvider.future);
  final repo = await ref.read(sessionRepositoryProvider.future);
  for (final id in ids) {
    await cleaner.deleteSessionFiles(id);
    await repo.deleteSession(id);
  }
  ref.invalidate(historyProvider);
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score});
  final int? score;
  @override
  Widget build(BuildContext context) {
    final c = context.sr.forScore(score);
    return Container(
      width: 48, height: 48,
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14)),
      alignment: Alignment.center,
      child: score == null
          ? Icon(Icons.hourglass_empty_rounded, size: 20, color: c.fg)
          : Text('$score', style: context.tt.titleLarge?.copyWith(color: c.fg)),
    );
  }
}
