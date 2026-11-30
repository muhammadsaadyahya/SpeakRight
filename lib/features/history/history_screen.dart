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
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(historyProvider.future),
        child: history.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Text("Couldn't load your history.")),
          data: (items) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Text('History', style: context.tt.headlineMedium),
              const SizedBox(height: 4),
              Text('Your past interviews. Reports open offline. Long-press one to delete it.',
                  style: context.tt.bodySmall),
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
                GestureDetector(
                  onLongPress: () => _confirmDelete(context, ref, h),
                  child: SrCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => ReportScreen(sessionId: h.id)))
                      .then((_) => ref.invalidate(historyProvider)),
                  child: Row(children: [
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
                      ScorePill(label: 'Unfinished',  // app closed mid-interview
                          colors: (fg: context.sr.muted, bg: context.sr.surface2)),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, color: context.sr.muted),
                  ]),
                ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// PRD F6 AC3: long-press → "Delete session" (with confirmation) removes its rows and
/// recording files.
Future<void> _confirmDelete(BuildContext context, WidgetRef ref, SessionSummary h) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Delete this interview?'),
      content: Text('${roles[h.role] ?? h.role} · ${levels[h.level] ?? h.level}, '
          '${relativeDay(h.createdAt).toLowerCase()}. Its report, answers and recordings are '
          'removed from this phone. This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
      ],
    ),
  );
  if (ok != true) return;
  await (await ref.read(recordingCleanerProvider.future)).deleteSessionFiles(h.id);
  await (await ref.read(sessionRepositoryProvider.future)).deleteSession(h.id);
  ref.invalidate(historyProvider);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Interview deleted.')));
  }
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
