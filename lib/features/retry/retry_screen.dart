import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/hold_to_think.dart';
import '../interview/widgets/listening_indicator.dart';
import '../report/report_screen.dart';
import 'retry_controller.dart';

/// Retry one answer and compare (PRD F5): question → your new answer → before/after.
class RetryScreen extends ConsumerStatefulWidget {
  const RetryScreen({super.key, required this.target, required this.original});
  final RetryTarget target;
  final Map<String, dynamic> original; // the answer from the report
  @override
  ConsumerState<RetryScreen> createState() => _RetryScreenState();
}

class _RetryScreenState extends ConsumerState<RetryScreen> {
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(retryControllerProvider);
    final c = ref.read(retryControllerProvider.notifier);
    final busy = s.phase == RetryPhase.speaking || s.phase == RetryPhase.listening ||
        s.phase == RetryPhase.analysing;

    return PopScope(
      canPop: !busy || s.phase == RetryPhase.speaking,
      child: Scaffold(
        appBar: AppBar(title: const Text('Retry this answer')),
        body: SafeArea(
          top: false,
          child: s.phase == RetryPhase.done && s.result != null
              ? _Comparison(before: widget.original, after: s.result!,
                  onAgain: () => c.start(widget.target))
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SrCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Eyebrow('Question'),
                        const SizedBox(height: 8),
                        Text(widget.target.question,
                            style: context.tt.titleLarge?.copyWith(height: 1.4, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    if (s.phase == RetryPhase.ready)
                      SrCard(
                        border: false,
                        color: context.sr.primarySoft,
                        child: Text(
                          'Your last answer scored ${widget.original['answer_score'] ?? '–'}. '
                          'Answer again: the same end-of-answer rules apply, no follow-ups. '
                          "Your interview's scores won't change.",
                          style: context.tt.bodyMedium),
                      ),
                    // The whole middle area is the press-and-hold target, as in the interview.
                    Expanded(
                      child: HoldToThink(
                      listening: s.phase == RetryPhase.listening,
                      onHold: s.onHold,
                      setHold: c.setHold,
                      voiceNote: s.voiceNote,
                      fill: true,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ListeningIndicator(phase: s.micPhase, size: 104),
                        const SizedBox(height: 6),
                        Text(switch (s.phase) {
                          RetryPhase.listening when s.onHold =>
                            'Thinking time: auto-end paused while you hold',
                          RetryPhase.listening when s.turnState == TurnState.armed =>
                            'Pause to finish, or tap Done',
                          RetryPhase.listening => "Speak when you're ready",
                          RetryPhase.analysing => 'Scoring your new answer…',
                          RetryPhase.speaking => 'Listen to the question',
                          _ => '',
                        }, style: context.tt.bodySmall),
                        if (s.phase == RetryPhase.error && s.error != null) ...[
                          const SizedBox(height: 12),
                          Text(s.error!.message, textAlign: TextAlign.center),
                        ],
                      ]),
                      ),
                    ),
                    if (s.phase == RetryPhase.listening)
                      FilledButton.icon(onPressed: c.done, icon: const Icon(Icons.check_rounded),
                          label: const Text('Done'))
                    else if (s.phase == RetryPhase.ready || s.phase == RetryPhase.error)
                      FilledButton.icon(
                        onPressed: () => c.start(widget.target),
                        icon: const Icon(Icons.mic_rounded),
                        label: Text(s.phase == RetryPhase.error ? 'Try again' : 'Start'),
                      ),
                  ]),
                ),
        ),
      ),
    );
  }
}

int? _int(Object? v) => v == null ? null : (v as num).round();

/// Before/after for one answer: each score with ▲/▼ and the change, plus both
/// transcripts (PRD F5 AC3).
class _Comparison extends StatelessWidget {
  const _Comparison({required this.before, required this.after, required this.onAgain});
  final Map<String, dynamic> before, after;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Answer', _int(before['answer_score']), _int(after['answer_score'])),
      ('Delivery', _int(before['delivery']), _int(after['delivery'])),
      ('Confidence', _int((before['confidence'] as Map?)?['score']),
          _int((after['confidence'] as Map?)?['score'])),
    ];
    final main = rows.first;
    final up = (main.$3 ?? 0) > (main.$2 ?? 0);
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
      children: [
        SrCard(
          child: Column(children: [
            Celebration(active: up, child: ScoreRing(score: main.$3, label: 'NEW ANSWER')),
            const SizedBox(height: 12),
            for (final (label, b, a) in rows) _DeltaRow(label: label, before: b, after: a),
            if (after['enough_speech'] == false)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Delivery and confidence need 30 s or more of speech.',
                    style: context.tt.bodySmall),
              ),
          ]),
        ),
        if ((after['key_mistake'] as String?)?.isNotEmpty == true) ...[
          const SizedBox(height: 12),
          SrCard(
            border: false,
            color: context.sr.badSoft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Eyebrow('Still to fix'),
              const SizedBox(height: 6),
              Text('${after['key_mistake']}'),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        Text('Before', style: context.tt.titleMedium),
        const SizedBox(height: 6),
        SrCard(child: HighlightedTranscript(text: '${before['transcript']}')),
        const SizedBox(height: 14),
        Text('Now', style: context.tt.titleMedium),
        const SizedBox(height: 6),
        SrCard(child: HighlightedTranscript(text: '${after['transcript']}')),
        if ((after['better_version'] as String?)?.isNotEmpty == true) ...[
          const SizedBox(height: 14),
          Text('A stronger version', style: context.tt.titleMedium),
          const SizedBox(height: 6),
          SrCard(border: false, color: context.sr.surface2, child: Text('${after['better_version']}')),
        ],
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(), child: const Text('Back to report')),
          ),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: onAgain, child: const Text('Try again'))),
        ]),
      ],
    );
  }
}

class _DeltaRow extends StatelessWidget {
  const _DeltaRow({required this.label, required this.before, required this.after});
  final String label;
  final int? before, after;
  @override
  Widget build(BuildContext context) {
    final d = (before == null || after == null) ? null : after! - before!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(child: Text(label, style: context.tt.bodyMedium)),
        Text('${before ?? '–'}', style: context.tt.bodyMedium?.copyWith(color: context.sr.muted)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.arrow_forward_rounded, size: 16, color: context.sr.muted),
        ),
        Text('${after ?? '–'}', style: context.tt.titleSmall),
        const SizedBox(width: 10),
        SizedBox(
          width: 58,
          child: d == null || d == 0
              ? Text(d == 0 ? '=' : '', textAlign: TextAlign.end, style: context.tt.bodySmall)
              : Align(
                  alignment: Alignment.centerRight,
                  child: ScorePill(
                    label: '${d > 0 ? '▲' : '▼'} ${d.abs()}',
                    colors: d > 0
                        ? (fg: context.sr.good, bg: context.sr.goodSoft)
                        : (fg: context.sr.bad, bg: context.sr.badSoft),
                  ),
                ),
        ),
      ]),
    );
  }
}
