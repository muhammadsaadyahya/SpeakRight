import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/hold_to_think.dart';
import '../interview/widgets/listening_indicator.dart';
import '../report/report_screen.dart' show HighlightedTranscript, SpeechItem;
import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import 'learn_content.dart';
import 'learn_progress.dart';
import 'practice_controller.dart';

/// One practice round (Learn tab): lesson → exercise (read / listen & repeat / Q&A) →
/// feedback on the track's skill → pass check → "try again with this tip" →
/// before/after → think about it.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key, required this.practice});
  final Practice practice;
  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  late final List<String> _pool = [...widget.practice.prompts]..shuffle();
  bool _fetching = false;
  final _key = Object(); // this screen's own practice state
  int _i = 0;
  bool _showLesson = true;
  bool _reveal = false; // listen & repeat: the line is hidden until after an attempt
  ({bool passed, String why})? _pass;

  String get _prompt => _pool[_i % _pool.length];

  /// Random question: fetch a NEW one from the topic banks (same skill is judged).
  Future<void> _newRandom() async {
    final p = widget.practice;
    setState(() => _fetching = true);
    try {
      final s = await ref.read(settingsProvider.future);
      final api = await ref.read(apiClientProvider.future);
      final behavioural = p.kind == PracticeKind.answer && p.track.questionType == 'behavioural';
      final q = await api.randomQuestion(
          level: s.lastLevel, kind: behavioural ? 'behavioural' : 'technical', role: s.lastRole);
      if (!mounted) return;
      ref.read(practiceControllerProvider(_key).notifier).reset();
      setState(() {
        _pool.add('${q['question']}');
        _i = _pool.length - 1;
        _pass = null;
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  void _another() {
    ref.read(practiceControllerProvider(_key).notifier).reset();
    setState(() {
      _i++;
      _reveal = false;
      _pass = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.practice;
    final s = ref.watch(practiceControllerProvider(_key));
    final c = ref.read(practiceControllerProvider(_key).notifier);
    ref.listen(practiceControllerProvider(_key), (prev, next) {
      if ((prev?.attempts.length ?? 0) < next.attempts.length) {
        final res = checkPass(p, next.attempts.last);
        setState(() {
          _pass = res;
          _reveal = true;
        });
        if (res.passed && p.level > 0) ref.read(learnProgressProvider.notifier).passed(p.track.id, p.level);
      }
    });
    final busy = s.phase == PracticePhase.speaking || s.phase == PracticePhase.listening ||
        s.phase == PracticePhase.analysing;
    final hasFeedback = s.attempts.isNotEmpty && !busy;
    final lesson = p.lesson;

    return Scaffold(
      appBar: AppBar(title: Text(p.title ?? p.track.title)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          // ------------------------------------------------ lesson (a different variant each time)
          SrCard(
            border: false,
            color: context.sr.primarySoft,
            onTap: () => setState(() => _showLesson = !_showLesson),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.menu_book_rounded, size: 18, color: context.cs.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(lesson.title, style: context.tt.titleMedium)),
                Icon(_showLesson ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: context.cs.primary),
              ]),
              if (_showLesson) ...[
                const SizedBox(height: 8),
                for (final pt in lesson.points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7, right: 10),
                        child: Container(width: 6, height: 6,
                            decoration: BoxDecoration(color: context.cs.primary, shape: BoxShape.circle)),
                      ),
                      Expanded(child: Text(pt, style: context.tt.bodyMedium)),
                    ]),
                  ),
                if (lesson.example != null) ...[
                  const SizedBox(height: 6),
                  const Eyebrow('Example'),
                  const SizedBox(height: 4),
                  Text(lesson.example!, style: context.tt.bodySmall?.copyWith(color: context.cs.onSurface)),
                ],
              ],
            ]),
          ),
          const SizedBox(height: 14),

          // ------------------------------------------------ the exercise
          SrCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Eyebrow(switch (p.format) {
                  ExerciseFormat.read => 'Read this aloud',
                  ExerciseFormat.repeat => 'Listen, then repeat',
                  ExerciseFormat.answer => p.level == 0 ? 'Random question' : 'Answer out loud',
                }),
                if (p.seconds != null && p.format == ExerciseFormat.answer) ...[
                  const SizedBox(width: 8),
                  ScorePill(
                      label: p.level > 0 && p.kind == PracticeKind.speech
                          ? '${timeWindow(p.seconds!).min}–${timeWindow(p.seconds!).max} s'
                          : '≈${p.seconds}s',
                      colors: (fg: context.sr.muted, bg: context.sr.surface2)),
                ],
              ]),
              const SizedBox(height: 4),
              if (p.format == ExerciseFormat.repeat && !_reveal)
                Row(children: [
                  Icon(Icons.hearing_rounded, color: context.sr.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('The interviewer will say a sentence. Repeat it the same way.',
                        style: context.tt.bodyMedium),
                  ),
                  TextButton(onPressed: () => setState(() => _reveal = true), child: const Text('Show the line')),
                ])
              else
                Text(_prompt,
                    style: (p.format == ExerciseFormat.read ? context.tt.bodyLarge : context.tt.titleMedium)
                        ?.copyWith(height: 1.55)),
              // on its own line, so a long label never overflows the header row
              if (!busy && (p.fromBank || _pool.length > 1))
                Align(
                  alignment: Alignment.centerRight,
                  child: p.fromBank
                      ? TextButton.icon(
                          onPressed: _fetching ? null : _newRandom,
                          icon: _fetching
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.casino_rounded, size: 18),
                          label: const Text('New question'),
                        )
                      : TextButton.icon(
                          onPressed: _another,
                          icon: const Icon(Icons.shuffle_rounded, size: 18),
                          label: const Text('Another'),
                        ),
                ),
            ]),
          ),

          // ------------------------------------------------ recording state
          if (busy) ...[
            const SizedBox(height: 18),
            HoldToThink(
              listening: s.phase == PracticePhase.listening,
              onHold: s.onHold,
              setHold: c.setHold,
              voiceNote: s.voiceNote,
              child: Column(children: [
                ListeningIndicator(phase: s.micPhase, size: 92),
                const SizedBox(height: 6),
                Text(switch (s.phase) {
                  PracticePhase.listening when s.onHold => 'Thinking time: auto-end paused while you hold',
                  PracticePhase.listening when s.turnState == TurnState.armed => 'Pause to finish, or tap Done',
                  PracticePhase.listening => p.format == ExerciseFormat.read ? 'Start reading' : "Speak when you're ready",
                  PracticePhase.speaking => p.format == ExerciseFormat.repeat ? 'Listen carefully' : 'Get ready',
                  PracticePhase.analysing => 'Checking how it went…',
                  _ => '',
                }, style: context.tt.bodySmall, textAlign: TextAlign.center),
              ]),
            ),
          ] else if (s.attempts.isEmpty) ...[
            const SizedBox(height: 18),
            Text('Read the lesson, then tap Start.', style: context.tt.bodySmall, textAlign: TextAlign.center),
          ],
          if (s.phase == PracticePhase.error && s.error != null) ...[
            const SizedBox(height: 12),
            SrCard(border: false, color: context.sr.badSoft, child: Text(s.error!.message)),
          ],

          // ------------------------------------------------ feedback
          if (hasFeedback) ...[
            const SizedBox(height: 16),
            if (_pass != null) _PassBanner(pass: _pass!, level: p.level),
            if (s.attempts.length >= 2) ...[
              const SizedBox(height: 12),
              _Compare(practice: p, before: s.attempts[s.attempts.length - 2], after: s.attempts.last),
            ],
            if (s.attempts.last['reading'] is Map) ...[
              const SizedBox(height: 12),
              _ReadingCard(reading: Map<String, dynamic>.from(s.attempts.last['reading'] as Map)),
            ],
            const SizedBox(height: 12),
            _Feedback(practice: p, result: s.attempts.last, attempt: s.attempts.length),
            const SizedBox(height: 12),
            SrCard(
              border: false,
              color: context.sr.surface2,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.lightbulb_rounded, size: 18, color: context.sr.warn),
                  const SizedBox(width: 8),
                  const Eyebrow('Try again with this tip'),
                ]),
                const SizedBox(height: 6),
                Text(p.tip, style: context.tt.bodyMedium),
              ]),
            ),
            if (s.attempts.length >= 2) ...[
              const SizedBox(height: 12),
              SrCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.psychology_alt_rounded, size: 18, color: context.cs.primary),
                    const SizedBox(width: 8),
                    const Eyebrow('Think about it'),
                  ]),
                  const SizedBox(height: 6),
                  Text(p.track.reflection, style: context.tt.bodyMedium),
                  const SizedBox(height: 8),
                  const TextField(minLines: 2, maxLines: 4,
                      decoration: InputDecoration(hintText: 'A note for yourself (not saved)')),
                ]),
              ),
            ],
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: s.phase == PracticePhase.listening
              ? FilledButton.icon(onPressed: c.done, icon: const Icon(Icons.check_rounded), label: const Text('Done'))
              : Row(children: [
                  if (_pass?.passed == true && p.level > 0 && p.level < 5) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                            builder: (_) => PracticeScreen(
                                practice: Practice.level(p.track, p.track.levels[p.level])))),
                        child: const Text('Next level'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () {
                              setState(() {
                                _showLesson = false;
                                if (p.format == ExerciseFormat.repeat) _reveal = false;
                              });
                              c.attempt(p, _prompt);
                            },
                      icon: Icon(s.attempts.isEmpty ? Icons.mic_rounded : Icons.replay_rounded),
                      label: Text(s.attempts.isEmpty ? 'Start' : 'Try again'),
                    ),
                  ),
                ]),
        ),
      ),
    );
  }
}

class _PassBanner extends StatelessWidget {
  const _PassBanner({required this.pass, required this.level});
  final ({bool passed, String why}) pass;
  final int level;
  @override
  Widget build(BuildContext context) {
    final ok = pass.passed;
    return SrCard(
      border: false,
      color: ok ? context.sr.goodSoft : context.sr.warnSoft,
      child: Row(children: [
        Celebration(
          active: ok,
          child: Icon(ok ? Icons.emoji_events_rounded : Icons.trending_up_rounded,
              color: ok ? context.sr.good : context.sr.warn, size: 30),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              ok
                  ? (level == 0 ? 'Well done!' : level == 5 ? 'Track complete!' : 'Level $level passed! Level ${level + 1} unlocked.')
                  : 'Not yet, try again',
              style: context.tt.titleSmall,
            ),
            Text(pass.why, style: context.tt.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

class _ReadingCard extends StatelessWidget {
  const _ReadingCard({required this.reading});
  final Map<String, dynamic> reading;
  @override
  Widget build(BuildContext context) {
    final acc = (reading['accuracy'] as num?)?.round() ?? 0;
    final missed = (reading['missed'] as List? ?? const []).cast<String>();
    final changed = (reading['changed'] as List? ?? const []).cast<String>();
    return SrCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Reading accuracy', style: context.tt.titleSmall),
          const Spacer(),
          ScorePill(label: '$acc%', score: acc),
        ]),
        if (missed.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Skipped: ${missed.join(', ')}', style: context.tt.bodySmall),
        ],
        if (changed.isNotEmpty)
          Text('Changed: ${changed.join(', ')}', style: context.tt.bodySmall),
        if (missed.isEmpty && changed.isEmpty)
          Text('Every word read correctly.', style: context.tt.bodySmall),
      ]),
    );
  }
}

/// Feedback on the latest attempt, focused on this track's skill.
class _Feedback extends StatelessWidget {
  const _Feedback({required this.practice, required this.result, required this.attempt});
  final Practice practice;
  final Map<String, dynamic> result;
  final int attempt;

  @override
  Widget build(BuildContext context) {
    final title = Text('Attempt $attempt', style: context.tt.titleMedium);
    if (practice.kind == PracticeKind.speech) {
      final focusKeys = practice.track.focus;
      final items = [for (final i in (result['feedback'] as List? ?? const [])) Map<String, dynamic>.from(i as Map)];
      final focus = items.where((i) => focusKeys.contains(i['key'])).toList();
      final others = items.where((i) => !focusKeys.contains(i['key'])).toList();
      return SrCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title,
          const SizedBox(height: 6),
          if (focus.isEmpty)
            Text('Not enough speech to judge this skill. Try a longer answer.', style: context.tt.bodySmall),
          for (final i in focus) SpeechItem(item: i),
          if (others.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Other speech numbers', style: context.tt.bodySmall),
                children: [for (final i in others) SpeechItem(item: i)],
              ),
            ),
          const SizedBox(height: 6),
          const Eyebrow('What you said'),
          const SizedBox(height: 4),
          HighlightedTranscript(text: '${result['transcript'] ?? ''}'),
        ]),
      );
    }
    final structure = result['structure'] as Map?;
    final score = (result['answer_score'] as num?)?.round();
    return SrCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          title,
          const Spacer(),
          ScorePill(label: 'Answer ${score ?? '–'}', score: score),
        ]),
        if (structure != null) ...[
          const SizedBox(height: 10),
          Eyebrow(structure['type'] == 'star' ? 'STAR parts' : 'Structure'),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in (structure['parts'] as Map).entries)
              ScorePill(
                label: '${switch ((e.value as Map)['status']) { 'present' => '✓', 'partial' => '~', _ => '✕' }}  '
                    '${_partLabel[e.key] ?? e.key}',
                colors: context.sr.forStatus(switch ((e.value as Map)['status']) {
                  'present' => 'good', 'partial' => 'close', _ => 'work'
                }),
              ),
          ]),
        ],
        if ((result['key_mistake'] as String?)?.isNotEmpty == true) ...[
          const SizedBox(height: 10),
          const Eyebrow('Main thing to fix'),
          Text('${result['key_mistake']}'),
        ],
        if ((result['better_version'] as String?)?.isNotEmpty == true) ...[
          const SizedBox(height: 10),
          const Eyebrow('A stronger version'),
          const SizedBox(height: 4),
          Text('${result['better_version']}', style: context.tt.bodySmall?.copyWith(color: context.cs.onSurface)),
        ],
        const SizedBox(height: 10),
        const Eyebrow('What you said'),
        const SizedBox(height: 4),
        HighlightedTranscript(text: '${result['transcript'] ?? ''}'),
      ]),
    );
  }
}

const _partLabel = {
  'situation': 'Situation', 'task': 'Task', 'action': 'Action', 'result': 'Result',
  'answer_first': 'Answer first', 'explains_why': 'Explains why', 'example': 'Example',
};

/// Before/after for the last two attempts.
class _Compare extends StatelessWidget {
  const _Compare({required this.practice, required this.before, required this.after});
  final Practice practice;
  final Map<String, dynamic> before, after;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    var improved = false;
    if (practice.kind == PracticeKind.speech) {
      Map<String, Map> byKey(Map<String, dynamic> r) =>
          {for (final i in (r['feedback'] as List? ?? const [])) '${(i as Map)['key']}': i};
      final b = byKey(before), a = byKey(after);
      const rank = {'work': 0, 'close': 1, 'good': 2, 'info': 1};
      for (final k in practice.track.focus) {
        if (!b.containsKey(k) || !a.containsKey(k)) continue;
        improved |= (rank[a[k]!['status']] ?? 1) > (rank[b[k]!['status']] ?? 1);
        rows.add(_Row(label: '${a[k]!['label']}', before: '${b[k]!['value']}', after: '${a[k]!['value']}',
            colors: context.sr.forStatus(a[k]!['status'] as String?)));
      }
      final ra = (after['reading'] as Map?)?['accuracy'], rb = (before['reading'] as Map?)?['accuracy'];
      if (ra != null && rb != null) {
        improved |= (ra as num) > (rb as num);
        rows.add(_Row(label: 'Reading accuracy', before: '$rb%', after: '$ra%',
            colors: context.sr.forScore(ra)));
      }
    } else {
      final b = (before['answer_score'] as num?)?.round(), a = (after['answer_score'] as num?)?.round();
      improved = (a ?? 0) > (b ?? 0);
      rows.add(_Row(label: 'Answer score', before: '${b ?? '–'}', after: '${a ?? '–'}',
          colors: context.sr.forScore(a)));
    }
    return SrCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Before → after', style: context.tt.titleMedium),
          const Spacer(),
          if (improved) ScorePill(label: '▲ Better', colors: (fg: context.sr.good, bg: context.sr.goodSoft)),
        ]),
        const SizedBox(height: 8),
        if (rows.isEmpty) Text('Not enough speech to compare.', style: context.tt.bodySmall),
        ...rows,
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.before, required this.after, required this.colors});
  final String label, before, after;
  final ({Color fg, Color bg}) colors;
  @override
  // Label on its own line, before -> after underneath: long values like
  // "30 words in 13 s (136 words/min)" used to squeeze the label to one letter wide.
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: context.tt.bodyMedium),
          const SizedBox(height: 4),
          Row(children: [
            Flexible(child: Text(before, style: context.tt.bodySmall)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Icon(Icons.arrow_forward_rounded, size: 14, color: context.sr.muted),
            ),
            Flexible(child: ScorePill(label: after, colors: colors)),
          ]),
        ]),
      );
}

/// "Read your own text": type or paste anything, read it aloud, see pace, pauses,
/// fillers and reading accuracy (owner request).
class ReadOwnTextScreen extends StatefulWidget {
  const ReadOwnTextScreen({super.key});
  @override
  State<ReadOwnTextScreen> createState() => _ReadOwnTextScreenState();
}

class _ReadOwnTextScreenState extends State<ReadOwnTextScreen> {
  final _text = TextEditingController();
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Read your own text')),
        body: ListView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Text('Write or paste a sentence or a paragraph, for example your self-introduction. '
                "Then read it aloud and see your pace, pauses, fillers and how accurately you read.",
                style: context.tt.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 5, maxLines: 12,
              maxLength: 1500,
              decoration: const InputDecoration(hintText: 'Your text…'),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton.icon(
              onPressed: _text.text.trim().split(RegExp(r'\s+')).length < 4
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PracticeScreen(practice: Practice(
                        track: readingTrack, level: 0, format: ExerciseFormat.read,
                        kind: PracticeKind.speech, prompts: [_text.text.trim()], title: 'Your text')))),
              icon: const Icon(Icons.chrome_reader_mode_rounded),
              label: const Text('Read it aloud'),
            ),
          ),
        ),
      );
}
