import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/api/api_client.dart';
import 'learn_content.dart';
import 'learn_progress.dart';
import 'practice_screen.dart';
import '../tech/tech_screens.dart';

/// Learn tab (owner design 2026-11-27): step-by-step tracks of 5 levels, each level a
/// different kind of exercise, plus a randomizer per track.
class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(learnProgressProvider).value ?? const {};
    int done(List<Track> ts) => ts.fold(0, (a, t) => a + (progress[t.id] ?? 0));
    void open(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text('Learn', style: context.tt.headlineMedium),
          const SizedBox(height: 4),
          Text('Step-by-step tracks. Pass a level to unlock the next.', style: context.tt.bodySmall),
          const SizedBox(height: 18),
          _SectionCard(
            icon: Icons.graphic_eq_rounded,
            title: 'Voice training',
            subtitle: 'Pace, pauses, fillers, an expressive voice and strong endings.',
            done: done(voiceTracks), total: voiceTracks.length * 5,
            onTap: () => open(const _TrackList(title: 'Voice training', tracks: voiceTracks)),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            icon: Icons.account_tree_rounded,
            title: 'Answer structure',
            subtitle: 'STAR stories and technical answers that get to the point.',
            done: done(structureTracks), total: structureTracks.length * 5,
            onTap: () => open(const _TrackList(title: 'Answer structure', tracks: structureTracks)),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            icon: Icons.forum_rounded,
            title: 'Question practice',
            subtitle: 'Common interview questions and your own questions.',
            done: progress[commonTrack.id] ?? 0, total: 5,
            onTap: () => open(const TrackScreen(track: commonTrack)),
          ),
          const SizedBox(height: 12),
          SrCard(
            onTap: () => open(const TechAreasScreen()),
            child: Row(children: [
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(gradient: SrColors.ai, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.code_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Technical prep', style: context.tt.titleMedium),
                  const SizedBox(height: 2),
                  Text('Backend, databases, operating systems and more: topic by topic, '
                      'fundamentals to advanced.', style: context.tt.bodySmall),
                ]),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: context.sr.muted),
            ]),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.icon, required this.title, required this.subtitle,
      required this.done, required this.total, required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final int done, total;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SrCard(
        onTap: onTap,
        child: Row(children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(gradient: SrColors.ai, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.tt.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: context.tt.bodySmall),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: SrBar(value: total == 0 ? 0 : done / total, gradient: true)),
                const SizedBox(width: 10),
                Text('$done/$total levels', style: context.tt.labelSmall),
              ]),
            ]),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: context.sr.muted),
        ]),
      );
}

class _TrackList extends ConsumerWidget {
  const _TrackList({required this.title, required this.tracks});
  final String title;
  final List<Track> tracks;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(learnProgressProvider).value ?? const {};
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          if (identical(tracks, voiceTracks)) ...[
            SrCard(
              border: false,
              color: context.sr.primarySoft,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ReadOwnTextScreen())),
              child: Row(children: [
                Icon(Icons.chrome_reader_mode_rounded, color: context.cs.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Read your own text', style: context.tt.titleSmall),
                    Text('Write a sentence or paragraph, read it aloud, check your pace.',
                        style: context.tt.bodySmall),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: context.sr.muted),
              ]),
            ),
            const SizedBox(height: 14),
          ],
          for (final t in tracks) ...[
            SrCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrackScreen(track: t))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, style: context.tt.titleSmall),
                    Text(t.subtitle, style: context.tt.bodySmall),
                    const SizedBox(height: 8),
                    _LevelDots(passed: progress[t.id] ?? 0),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: context.sr.muted),
              ]),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _LevelDots extends StatelessWidget {
  const _LevelDots({required this.passed});
  final int passed;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 1; i <= 5; i++)
          Container(
            margin: const EdgeInsets.only(right: 5),
            width: 22, height: 6,
            decoration: BoxDecoration(
              gradient: i <= passed ? SrColors.ai : null,
              color: i <= passed ? null : context.sr.surface2,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 4),
        Text('$passed/5', style: context.tt.labelSmall),
      ]);
}

String formatLabel(ExerciseFormat f, int? seconds) => switch (f) {
      ExerciseFormat.read => 'Read aloud',
      ExerciseFormat.repeat => 'Listen & repeat',
      ExerciseFormat.answer => seconds == null ? 'Q&A' : 'Q&A · ${seconds}s',
    };

/// One track: the randomizer, then the 5-level path.
class TrackScreen extends ConsumerStatefulWidget {
  const TrackScreen({super.key, required this.track});
  final Track track;
  @override
  ConsumerState<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends ConsumerState<TrackScreen> {
  bool _fetching = false;

  Future<void> _random() async {
    setState(() => _fetching = true);
    try {
      final s = await ref.read(settingsProvider.future);
      final api = await ref.read(apiClientProvider.future);
      final behavioural = widget.track.kind == PracticeKind.answer && widget.track.questionType == 'behavioural';
      final q = await api.randomQuestion(
          level: s.lastLevel, kind: behavioural ? 'behavioural' : 'technical', role: s.lastRole);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PracticeScreen(practice: Practice.random(widget.track, '${q['question']}'))));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.track;
    final passed = ref.watch(learnProgressProvider).value?[t.id] ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text(t.title)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(t.subtitle, style: context.tt.bodySmall),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: SrBar(value: passed / 5, gradient: true, height: 8)),
            const SizedBox(width: 10),
            Text('$passed of 5 passed', style: context.tt.labelMedium),
          ]),
          const SizedBox(height: 16),
          // randomizer
          SrCard(
            border: false,
            color: context.sr.primarySoft,
            onTap: _fetching ? null : _random,
            child: Row(children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(gradient: SrColors.ai, borderRadius: BorderRadius.circular(14)),
                child: _fetching
                    ? const Padding(padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.casino_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Random question', style: context.tt.titleSmall),
                  Text('A random question from the interview topics, judged on ${t.title.toLowerCase()}.',
                      style: context.tt.bodySmall),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          const Eyebrow('Your path'),
          const SizedBox(height: 10),
          for (final l in t.levels)
            _LevelNode(
              level: l,
              state: l.n <= passed ? 'done' : (l.n == passed + 1 ? 'next' : 'locked'),
              last: l.n == 5,
              onTap: l.n <= passed + 1
                  ? () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PracticeScreen(practice: Practice.level(t, l))))
                  : null,
            ),
          if (t.id == commonTrack.id) ...[
            const SizedBox(height: 8),
            SrCard(
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const MyQuestionsScreen())),
              child: Row(children: [
                Icon(Icons.edit_note_rounded, color: context.cs.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('My questions', style: context.tt.titleSmall),
                    Text('Write your own questions and practise them.', style: context.tt.bodySmall),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: context.sr.muted),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _LevelNode extends StatelessWidget {
  const _LevelNode({required this.level, required this.state, required this.last, this.onTap});
  final Level level;
  final String state; // done | next | locked
  final bool last;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final locked = state == 'locked';
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 40,
          child: Column(children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: state == 'locked' ? null : SrColors.ai,
                color: locked ? context.sr.surface2 : null,
              ),
              alignment: Alignment.center,
              child: switch (state) {
                'done' => const Icon(Icons.check_rounded, color: Colors.white, size: 20),
                'locked' => Icon(Icons.lock_rounded, color: context.sr.muted, size: 16),
                _ => Text('${level.n}', style: context.tt.titleSmall?.copyWith(color: Colors.white)),
              },
            ),
            if (!last)
              Expanded(child: Container(width: 2, color: state == 'done' ? context.cs.primary : context.sr.outline)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Opacity(
              opacity: locked ? .55 : 1,
              child: SrCard(
                onTap: onTap,
                color: state == 'next' ? context.sr.primarySoft : null,
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('Level ${level.n} · ${level.title}', style: context.tt.titleSmall)),
                    ScorePill(label: formatLabel(level.format, level.seconds),
                        colors: (fg: context.sr.muted, bg: context.sr.surface2)),
                  ]),
                  const SizedBox(height: 4),
                  Text(level.goal, style: context.tt.bodySmall),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ question practice
/// Your own practice questions, saved on the phone (settings table, key "my_questions").
class MyQuestions extends AsyncNotifier<List<String>> {
  static const _key = 'my_questions';
  @override
  Future<List<String>> build() async {
    final db = await ref.watch(databaseProvider.future);
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [_key]);
    if (rows.isEmpty) return [];
    return (jsonDecode(rows.first['value'] as String) as List).cast<String>();
  }

  Future<void> _save(List<String> list) async {
    final db = await ref.read(databaseProvider.future);
    await db.insert('settings', {'key': _key, 'value': jsonEncode(list)},
        conflictAlgorithm: ConflictAlgorithm.replace);
    state = AsyncData(list);
  }

  Future<void> add(String q) async {
    final t = q.trim();
    if (t.isEmpty) return;
    await _save([t, ...(state.value ?? const []).where((x) => x != t)]);
  }

  Future<void> remove(String q) => _save([...(state.value ?? const [])]..remove(q));
}

final myQuestionsProvider = AsyncNotifierProvider<MyQuestions, List<String>>(MyQuestions.new);

class MyQuestionsScreen extends ConsumerStatefulWidget {
  const MyQuestionsScreen({super.key});
  @override
  ConsumerState<MyQuestionsScreen> createState() => _MyQuestionsScreenState();
}

class _MyQuestionsScreenState extends ConsumerState<MyQuestionsScreen> {
  final _new = TextEditingController();

  @override
  void dispose() {
    _new.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myQuestionsProvider).value ?? const <String>[];
    return Scaffold(
      appBar: AppBar(title: const Text('My questions')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: _new,
                minLines: 1, maxLines: 3,
                decoration: const InputDecoration(hintText: 'Write a question you expect'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add',
              onPressed: () async {
                await ref.read(myQuestionsProvider.notifier).add(_new.text);
                _new.clear();
              },
              icon: const Icon(Icons.add_rounded),
            ),
          ]),
          const SizedBox(height: 14),
          if (mine.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Add a question you expect in your next interview, then practise it.',
                  style: context.tt.bodySmall, textAlign: TextAlign.center),
            ),
          for (final q in mine) ...[
            SrCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PracticeScreen(practice: Practice.random(commonTrack, q, fromBank: false)))),
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(children: [
                Expanded(child: Text(q, style: context.tt.bodyMedium)),
                IconButton(
                  tooltip: 'Remove',
                  icon: Icon(Icons.close_rounded, color: context.sr.muted, size: 20),
                  onPressed: () => ref.read(myQuestionsProvider.notifier).remove(q),
                ),
                Icon(Icons.play_circle_fill_rounded, color: context.cs.primary, size: 28),
              ]),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
