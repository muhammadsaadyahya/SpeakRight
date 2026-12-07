import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/hold_to_think.dart';
import '../interview/widgets/listening_indicator.dart';
import 'tech_practice_controller.dart';
import 'tech_repository.dart';

/// Learn > Technical prep (owner 2026-12-01/02): areas -> modules -> topics -> questions
/// ordered fundamentals -> intermediate -> advanced. Content comes from the backend's
/// modular JSON bank; mastery (weak / good / strong) from the phone's topic_attempts table.

/// The 10 planned areas, in the owner's order. Areas the backend doesn't have yet show
/// as "Coming soon".
const techAreaPlan = [
  ('ai_engineer', 'AI Engineer', Icons.auto_awesome_rounded),
  ('aiml', 'AI / ML', Icons.psychology_rounded),
  ('system_design', 'System Design', Icons.hub_rounded),
  ('backend', 'Backend', Icons.dns_rounded),
  ('frontend', 'Frontend', Icons.web_rounded),
  ('dsa', 'DSA', Icons.account_tree_rounded),
  ('oop', 'OOP', Icons.category_rounded),
  ('lld', 'Low Level Design', Icons.schema_rounded),
  ('db', 'Databases', Icons.storage_rounded),
  ('os', 'Operating Systems', Icons.memory_rounded),
];

const depthLabel = {'fundamentals': 'Fundamentals', 'intermediate': 'Intermediate', 'advanced': 'Advanced'};
const typeLabel = {'theory': 'Theory', 'scenario': 'Scenario', 'daily_life': 'Daily life', 'pattern': 'Pattern'};

final techAreasProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
    (ref) async => (await ref.watch(apiClientProvider.future)).techAreas());

final _techTopicProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, key) async {
  final parts = key.split('/');
  return (await ref.watch(apiClientProvider.future)).techTopic(parts[0], parts[1]);
});

final _areaMasteryProvider = FutureProvider.autoDispose.family<Map<String, TopicMastery>, String>(
    (ref, areaId) async => (await ref.watch(techRepositoryProvider.future)).areaMastery(areaId));

final _topicLatestProvider = FutureProvider.autoDispose.family<Map<String, QuestionResult>, String>((ref, key) async {
  final parts = key.split('/');
  return (await ref.watch(techRepositoryProvider.future)).latestForTopic(parts[0], parts[1]);
});

({Color fg, Color bg}) masteryColors(BuildContext context, Mastery m) => switch (m) {
      Mastery.strong => (fg: context.sr.good, bg: context.sr.goodSoft),
      Mastery.good => (fg: context.sr.warn, bg: context.sr.warnSoft),
      Mastery.weak => (fg: context.sr.bad, bg: context.sr.badSoft),
      Mastery.notTried => (fg: context.sr.muted, bg: context.sr.surface2),
    };

String masteryText(Mastery m) => switch (m) {
      Mastery.strong => 'Strong',
      Mastery.good => 'Good',
      Mastery.weak => 'Weak',
      Mastery.notTried => 'Not tried',
    };

class _AiBadge extends StatelessWidget {
  const _AiBadge();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(gradient: SrColors.ai, borderRadius: BorderRadius.circular(999)),
        child: Text('AI-specific',
            style: context.tt.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
      );
}

Widget _loadError(BuildContext context, VoidCallback retry) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text("Couldn't load this. Is the backend running?", style: context.tt.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: retry, child: const Text('Try again')),
        ]),
      ),
    );

// ===================================================================== areas
class TechAreasScreen extends ConsumerWidget {
  const TechAreasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final areas = ref.watch(techAreasProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Technical prep')),
      body: areas.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _loadError(context, () => ref.invalidate(techAreasProvider)),
        data: (list) {
          final byId = {for (final a in list) a['id'] as String: a};
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text('Learn each topic in depth: questions go from fundamentals to advanced. '
                  'Answer out loud; we check which key points you covered.',
                  style: context.tt.bodySmall),
              const SizedBox(height: 16),
              for (final (id, title, icon) in techAreaPlan) ...[
                byId[id] == null
                    ? _ComingSoonTile(title: title, icon: icon)
                    : _AreaTile(area: byId[id]!, icon: icon),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AreaTile extends ConsumerWidget {
  const _AreaTile({required this.area, required this.icon});
  final Map<String, dynamic> area;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = area['id'] as String;
    final topics = [for (final m in area['modules'] as List) ...(m['topics'] as List)];
    final mastery = ref.watch(_areaMasteryProvider(id)).value ?? const {};
    final strong = mastery.values.where((m) => m.level == Mastery.strong).length;
    return SrCard(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => TechAreaScreen(area: area)))
          .then((_) => ref.invalidate(_areaMasteryProvider(id))),
      child: Row(children: [
        Container(
          width: 48, height: 48,
          decoration: BoxDecoration(gradient: SrColors.ai, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: Colors.white),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(area['title'] as String, style: context.tt.titleMedium),
            const SizedBox(height: 2),
            Text('${topics.length} topics · ${mastery.length} practised · $strong strong',
                style: context.tt.bodySmall),
            const SizedBox(height: 8),
            SrBar(value: topics.isEmpty ? 0 : mastery.length / topics.length, gradient: true),
          ]),
        ),
        const SizedBox(width: 6),
        Icon(Icons.chevron_right_rounded, color: context.sr.muted),
      ]),
    );
  }
}

class _ComingSoonTile extends StatelessWidget {
  const _ComingSoonTile({required this.title, required this.icon});
  final String title;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SrCard(
        border: false,
        color: context.sr.surface2,
        child: Row(children: [
          Icon(icon, color: context.sr.muted),
          const SizedBox(width: 14),
          Expanded(child: Text(title, style: context.tt.titleSmall?.copyWith(color: context.sr.muted))),
          Text('Coming soon', style: context.tt.labelSmall),
        ]),
      );
}

// ===================================================================== one area
class TechAreaScreen extends ConsumerWidget {
  const TechAreaScreen({super.key, required this.area});
  final Map<String, dynamic> area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = area['id'] as String;
    final mastery = ref.watch(_areaMasteryProvider(id)).value ?? const {};
    final weak = mastery.values.fold(0, (a, m) => a + m.weakCount);
    void refresh() => ref.invalidate(_areaMasteryProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text(area['title'] as String)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(area['description'] as String? ?? '', style: context.tt.bodySmall),
          if (weak > 0) ...[
            const SizedBox(height: 14),
            SrCard(
              border: false,
              color: context.sr.badSoft,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => ReviseWeakScreen(areaId: id)))
                  .then((_) => refresh()),
              child: Row(children: [
                Icon(Icons.replay_circle_filled_rounded, color: context.sr.bad),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Revise weak questions ($weak)',
                      style: context.tt.titleSmall?.copyWith(color: context.sr.bad)),
                ),
                Icon(Icons.chevron_right_rounded, color: context.sr.bad),
              ]),
            ),
          ],
          for (final m in area['modules'] as List) ...[
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: Text(m['title'] as String, style: context.tt.titleMedium)),
              if (m['ai_specific'] == true) const _AiBadge(),
            ]),
            const SizedBox(height: 8),
            for (final t in m['topics'] as List) ...[
              _TopicTile(
                topic: Map<String, dynamic>.from(t as Map),
                mastery: mastery[t['id']],
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(
                        builder: (_) => TechTopicScreen(areaId: id, summary: Map<String, dynamic>.from(t))))
                    .then((_) => refresh()),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({required this.topic, required this.mastery, required this.onTap});
  final Map<String, dynamic> topic;
  final TopicMastery? mastery;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final level = mastery?.level ?? Mastery.notTried;
    final total = topic['questions'] as int;
    return SrCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(children: [
        SizedBox(
          width: 44,
          child: Text(topic['lecture'] as String? ?? '',
              style: context.tt.labelMedium?.copyWith(color: context.cs.primary, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(topic['title'] as String, style: context.tt.titleSmall),
            const SizedBox(height: 2),
            Text('${mastery?.answered ?? 0}/$total answered', style: context.tt.bodySmall),
          ]),
        ),
        const SizedBox(width: 8),
        ScorePill(label: masteryText(level), colors: masteryColors(context, level)),
      ]),
    );
  }
}

// ===================================================================== one topic
class TechTopicScreen extends ConsumerStatefulWidget {
  const TechTopicScreen({super.key, required this.areaId, required this.summary});
  final String areaId;
  final Map<String, dynamic> summary;
  @override
  ConsumerState<TechTopicScreen> createState() => _TechTopicScreenState();
}

class _TechTopicScreenState extends ConsumerState<TechTopicScreen> {
  String? _depth; // null = all depths (owner: optional filter for revision)
  bool _showPoints = true;

  String get _key => '${widget.areaId}/${widget.summary['id']}';

  void _open(Map<String, dynamic> topic, List<Map<String, dynamic>> qs, int index) {
    final items = [for (final q in qs) TechItem(topicId: topic['id'] as String, topicTitle: topic['title'] as String, question: q)];
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TechQuestionScreen(areaId: widget.areaId, items: items, index: index)))
        .then((_) => ref.invalidate(_topicLatestProvider(_key)));
  }

  @override
  Widget build(BuildContext context) {
    final topic = ref.watch(_techTopicProvider(_key));
    final latest = ref.watch(_topicLatestProvider(_key)).value ?? const {};
    return Scaffold(
      appBar: AppBar(title: Text(widget.summary['title'] as String)),
      body: topic.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _loadError(context, () => ref.invalidate(_techTopicProvider(_key))),
        data: (t) {
          final all = [for (final q in t['questions'] as List) Map<String, dynamic>.from(q as Map)];
          final qs = _depth == null ? all : all.where((q) => q['depth'] == _depth).toList();
          final next = qs.indexWhere((q) => !latest.containsKey(q['id']));
          return Stack(children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
              children: [
                Row(children: [
                  if ((t['lecture'] as String? ?? '').isNotEmpty)
                    ScorePill(label: t['lecture'] as String, colors: (fg: context.cs.primary, bg: context.sr.primarySoft)),
                  if (t['ai_specific'] == true) ...[const SizedBox(width: 8), const _AiBadge()],
                ]),
                const SizedBox(height: 8),
                Text(t['summary'] as String, style: context.tt.bodySmall),
                const SizedBox(height: 14),
                SrCard(
                  border: false,
                  color: context.sr.primarySoft,
                  onTap: () => setState(() => _showPoints = !_showPoints),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.menu_book_rounded, size: 18, color: context.cs.primary),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Key points', style: context.tt.titleMedium)),
                      Icon(_showPoints ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: context.cs.primary),
                    ]),
                    if (_showPoints)
                      for (final k in t['key_points'] as List) ...[
                        const SizedBox(height: 8),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7, right: 10),
                            child: Container(width: 6, height: 6,
                                decoration: BoxDecoration(color: context.cs.primary, shape: BoxShape.circle)),
                          ),
                          Expanded(child: Text(k as String, style: context.tt.bodyMedium)),
                        ]),
                      ],
                  ]),
                ),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  ChoiceChip(label: Text('All (${all.length})'), selected: _depth == null,
                      onSelected: (_) => setState(() => _depth = null)),
                  for (final d in depthLabel.keys)
                    ChoiceChip(
                      label: Text('${depthLabel[d]} (${all.where((q) => q['depth'] == d).length})'),
                      selected: _depth == d,
                      onSelected: (_) => setState(() => _depth = d),
                    ),
                ]),
                const SizedBox(height: 12),
                // Owner 2026-12-02: no question list here. Questions are a surprise and only
                // appear one at a time when the interviewer asks them. Only progress is shown.
                _TopicProgress(questions: qs, latest: latest),
              ],
            ),
            Positioned(
              left: 20, right: 20, bottom: 12 + MediaQuery.paddingOf(context).bottom,
              child: FilledButton.icon(
                onPressed: qs.isEmpty ? null : () => _open(t, qs, next < 0 ? 0 : next),
                icon: const Icon(Icons.mic_rounded),
                label: Text(next < 0 ? 'Practise again from the start' : next == 0 ? 'Start' : 'Continue (question ${next + 1})'),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// Progress for the selected depth: answered count and weak/good/strong totals. No
/// question text (questions stay a surprise).
class _TopicProgress extends StatelessWidget {
  const _TopicProgress({required this.questions, required this.latest});
  final List<Map<String, dynamic>> questions;
  final Map<String, QuestionResult> latest;

  @override
  Widget build(BuildContext context) {
    final results = [for (final q in questions) latest[q['id']]].whereType<QuestionResult>().toList();
    int count(Mastery m) => results.where((r) => masteryOf(r.rating) == m).length;
    return SrCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${results.length} of ${questions.length} questions answered', style: context.tt.titleSmall),
        const SizedBox(height: 8),
        SrBar(value: questions.isEmpty ? 0 : results.length / questions.length, gradient: true),
        if (results.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final m in [Mastery.strong, Mastery.good, Mastery.weak])
              if (count(m) > 0) ScorePill(label: '${count(m)} ${masteryText(m).toLowerCase()}', colors: masteryColors(context, m)),
          ]),
        ],
        const SizedBox(height: 10),
        Text('Questions go from fundamentals to advanced. Each one is asked out loud, one at a time.',
            style: context.tt.bodySmall),
      ]),
    );
  }
}

// ===================================================================== revise weak
class ReviseWeakScreen extends ConsumerStatefulWidget {
  const ReviseWeakScreen({super.key, required this.areaId});
  final String areaId;
  @override
  ConsumerState<ReviseWeakScreen> createState() => _ReviseWeakScreenState();
}

class _ReviseWeakScreenState extends ConsumerState<ReviseWeakScreen> {
  late final Future<List<TechItem>> _items = _load(); // loaded once, not on every rebuild
  String get areaId => widget.areaId;

  Future<List<TechItem>> _load() async {
    final weak = await (await ref.read(techRepositoryProvider.future)).weakQuestions(areaId);
    final api = await ref.read(apiClientProvider.future);
    final items = <TechItem>[];
    final topics = <String, Map<String, dynamic>>{};
    for (final w in weak) {
      final t = topics[w.topicId] ??= await api.techTopic(areaId, w.topicId);
      final q = (t['questions'] as List).cast<Map>().where((q) => q['id'] == w.questionId).firstOrNull;
      if (q != null) {
        items.add(TechItem(topicId: w.topicId, topicTitle: t['title'] as String, question: Map<String, dynamic>.from(q)));
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Revise weak questions')),
        body: FutureBuilder<List<TechItem>>(
          future: _items,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text("Couldn't load your weak questions.", style: context.tt.bodyMedium));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final items = snap.data!;
            if (items.isEmpty) {
              return Center(child: Text('No weak questions left. Nice work!', style: context.tt.bodyMedium));
            }
            // No question text here either: only how many are waiting and from which topics.
            final topics = {for (final it in items) it.topicTitle};
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                Text('${items.length} ${items.length == 1 ? 'question' : 'questions'} where your latest answer '
                    'missed most key points. Answer them again; a better answer moves them out of this list.',
                    style: context.tt.bodyMedium),
                const SizedBox(height: 14),
                SrCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Eyebrow('From these topics'),
                    const SizedBox(height: 6),
                    for (final t in topics) Text('• $t', style: context.tt.bodyMedium),
                  ]),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                      builder: (_) => TechQuestionScreen(areaId: areaId, items: items, index: 0, revise: true))),
                  icon: const Icon(Icons.mic_rounded),
                  label: const Text('Start revising'),
                ),
              ],
            );
          },
        ),
      );
}

// ===================================================================== one question
class TechItem {
  const TechItem({required this.topicId, required this.topicTitle, required this.question});
  final String topicId, topicTitle;
  final Map<String, dynamic> question;
}

class TechQuestionScreen extends ConsumerStatefulWidget {
  const TechQuestionScreen({super.key, required this.areaId, required this.items, required this.index,
      this.revise = false});
  final String areaId;
  final List<TechItem> items;
  final int index;

  /// Revising weak questions: start fresh (question hidden, no saved answer shown).
  final bool revise;
  @override
  ConsumerState<TechQuestionScreen> createState() => _TechQuestionScreenState();
}

class _TechQuestionScreenState extends ConsumerState<TechQuestionScreen> {
  final _key = Object();
  TechItem get _item => widget.items[widget.index];

  @override
  void initState() {
    super.initState();
    // Already answered before? Show that result first; "Answer again" records a new one.
    // Not when revising: then it must be a fresh surprise again.
    if (widget.revise) return;
    Future.microtask(() async {
      final repo = await ref.read(techRepositoryProvider.future);
      final saved = await repo.lastResult(widget.areaId, _item.topicId, _item.question['id'] as String);
      if (saved != null && mounted) ref.read(techPracticeProvider(_key).notifier).showSaved(saved);
    });
  }

  Widget _button({required bool primary, required VoidCallback? onPressed, required IconData icon,
          required String label}) =>
      primary
          ? FilledButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(label))
          : OutlinedButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(label));

  void _next() => Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => TechQuestionScreen(areaId: widget.areaId, items: widget.items, index: widget.index + 1,
          revise: widget.revise)));

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(techPracticeProvider(_key));
    final c = ref.read(techPracticeProvider(_key).notifier);
    final q = _item.question;
    final hasNext = widget.index + 1 < widget.items.length;
    return Scaffold(
      appBar: AppBar(title: Text('${_item.topicTitle} · ${widget.index + 1}/${widget.items.length}')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          SrCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 6, children: [
                ScorePill(label: depthLabel[q['depth']] ?? '', colors: (fg: context.cs.primary, bg: context.sr.primarySoft)),
                ScorePill(label: typeLabel[q['type']] ?? '', colors: (fg: context.sr.muted, bg: context.sr.surface2)),
              ]),
              const SizedBox(height: 10),
              // Surprise question (owner 2026-12-02): hidden until you tap Answer and the
              // interviewer starts asking it; shown afterwards with your result.
              if (s.phase != TechPhase.ready || s.result != null)
                Text(q['q'] as String, style: context.tt.titleMedium?.copyWith(height: 1.5))
              else
                Row(children: [
                  Icon(Icons.visibility_off_rounded, color: context.sr.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('The question is a surprise, like in a real interview. '
                        'It appears when the interviewer asks it.', style: context.tt.bodyMedium),
                  ),
                ]),
            ]),
          ),
          if (s.busy) ...[
            const SizedBox(height: 18),
            HoldToThink(
              listening: s.phase == TechPhase.listening,
              onHold: s.onHold,
              setHold: c.setHold,
              voiceNote: s.voiceNote,
              child: Column(children: [
                ListeningIndicator(phase: s.micPhase, size: 92),
                const SizedBox(height: 6),
                Text(switch (s.phase) {
                  TechPhase.listening when s.onHold => 'Thinking time: auto-end paused while you hold',
                  TechPhase.listening when s.turnState == TurnState.armed => 'Pause to finish, or tap Done',
                  TechPhase.listening => "Speak when you're ready",
                  TechPhase.speaking => 'Listen to the question',
                  TechPhase.analysing => 'Checking which key points you covered…',
                  _ => '',
                }, style: context.tt.bodySmall, textAlign: TextAlign.center),
              ]),
            ),
          ] else if (s.result == null && s.phase != TechPhase.error) ...[
            const SizedBox(height: 18),
            Text('Tap Answer. Explain it the way you would in an interview.',
                style: context.tt.bodySmall, textAlign: TextAlign.center),
          ],
          if (s.phase == TechPhase.error && s.error != null) ...[
            const SizedBox(height: 12),
            SrCard(border: false, color: context.sr.badSoft, child: Text(s.error!.message)),
          ],
          if (s.result != null && !s.busy) ...[
            const SizedBox(height: 14),
            TechFeedback(result: s.result!),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: s.phase == TechPhase.listening
              ? FilledButton.icon(onPressed: c.done, icon: const Icon(Icons.check_rounded), label: const Text('Done'))
              : Row(children: [
                  // Before answering, Answer is the main button; after, Next is.
                  Expanded(
                    child: _button(
                      primary: s.result == null,
                      onPressed: s.busy ? null : () => c.answer(areaId: widget.areaId, topicId: _item.topicId, question: q),
                      icon: s.result == null ? Icons.mic_rounded : Icons.replay_rounded,
                      label: s.result == null ? 'Answer' : 'Answer again',
                    ),
                  ),
                  if (hasNext) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: _button(
                        primary: s.result != null,
                        onPressed: s.busy ? null : _next,
                        icon: Icons.arrow_forward_rounded,
                        label: s.result == null ? 'Skip' : 'Next',
                      ),
                    ),
                  ],
                ]),
        ),
      ),
    );
  }
}

/// Checklist feedback: which key points were covered, mistakes, feedback, model answer.
class TechFeedback extends StatefulWidget {
  const TechFeedback({super.key, required this.result});
  final Map<String, dynamic> result;
  @override
  State<TechFeedback> createState() => _TechFeedbackState();
}

class _TechFeedbackState extends State<TechFeedback> {
  bool _model = false, _heard = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final m = masteryOf(r['rating'] as String?);
    final points = [for (final p in r['points'] as List? ?? const []) Map<String, dynamic>.from(p as Map)];
    final mistakes = (r['mistakes'] as List? ?? const []).cast<String>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SrCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            ScorePill(label: masteryText(m), colors: masteryColors(context, m)),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Covered ${r['covered']} of ${r['total']} key points'
                  '${(r['partly'] ?? 0) > 0 ? ' (+${r['partly']} partly)' : ''}',
                  style: context.tt.titleSmall),
            ),
          ]),
          const SizedBox(height: 12),
          for (final p in points)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(
                  switch (p['covered']) {
                    'yes' => Icons.check_circle_rounded,
                    'partly' => Icons.adjust_rounded,
                    _ => Icons.cancel_rounded,
                  },
                  size: 20,
                  color: switch (p['covered']) {
                    'yes' => context.sr.good,
                    'partly' => context.sr.warn,
                    _ => context.sr.bad,
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p['point'] as String, style: context.tt.bodyMedium),
                    if ((p['note'] as String? ?? '').isNotEmpty)
                      Text(p['note'] as String, style: context.tt.bodySmall),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
      if (mistakes.isNotEmpty) ...[
        const SizedBox(height: 12),
        SrCard(
          border: false,
          color: context.sr.badSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Eyebrow('Not quite right', color: context.sr.bad),
            const SizedBox(height: 6),
            for (final x in mistakes)
              Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $x', style: context.tt.bodyMedium)),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      SrCard(
        border: false,
        color: context.sr.surface2,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.lightbulb_rounded, size: 18, color: context.sr.warn),
            const SizedBox(width: 8),
            const Eyebrow('Feedback'),
          ]),
          const SizedBox(height: 6),
          Text(r['feedback'] as String? ?? '', style: context.tt.bodyMedium),
        ]),
      ),
      const SizedBox(height: 12),
      _Expandable(
        title: 'Model answer',
        icon: Icons.school_rounded,
        open: _model,
        onTap: () => setState(() => _model = !_model),
        child: Text(r['model_answer'] as String? ?? '', style: context.tt.bodyMedium?.copyWith(height: 1.5)),
      ),
      const SizedBox(height: 12),
      _Expandable(
        title: 'What we heard',
        icon: Icons.hearing_rounded,
        open: _heard,
        onTap: () => setState(() => _heard = !_heard),
        child: Text(r['transcript'] as String? ?? '', style: context.tt.bodySmall),
      ),
    ]);
  }
}

class _Expandable extends StatelessWidget {
  const _Expandable({required this.title, required this.icon, required this.open, required this.onTap, required this.child});
  final String title;
  final IconData icon;
  final bool open;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) => SrCard(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: context.cs.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: context.tt.titleSmall)),
            Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: context.sr.muted),
          ]),
          if (open) ...[const SizedBox(height: 8), child],
        ]),
      );
}
