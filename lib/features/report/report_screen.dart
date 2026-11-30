import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/api/api_client.dart';
import '../retry/retry_controller.dart';
import '../retry/retry_screen.dart';
import 'listen_to_answer.dart';
import 'report_controller.dart';

/// The feedback report (PRD F4), in the approved design (docs/design/mockups.html).
class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(reportControllerProvider(sessionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Your feedback')),
      body: report.when(
        loading: () => const _Analysing(),
        error: (e, _) => _ErrorView(
          message: e is ApiException
              ? (e.isNetwork
                  ? "Couldn't reach the server. Your answers are saved; try again."
                  : e.message)
              : 'Something went wrong building the report.',
          onRetry: () => ref.read(reportControllerProvider(sessionId).notifier).retry(),
        ),
        data: (r) => _ReportView(report: r, sessionId: sessionId),
      ),
    );
  }
}

class _Analysing extends StatelessWidget {
  const _Analysing();
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 170, child: Illustration('analysing')),
            const SizedBox(height: 20),
            Text('Analysing your answers…', style: context.tt.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text('Content, structure, pace, fillers and confidence. Up to a minute.',
                style: context.tt.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            const SizedBox(width: 160, child: LinearProgressIndicator()),
          ]),
        ),
      );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_rounded, size: 40, color: context.sr.muted),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ]),
        ),
      );
}

int? _int(Object? v) => v == null ? null : (v as num).round();

class _ReportView extends ConsumerWidget {
  const _ReportView({required this.report, required this.sessionId});
  final Map<String, dynamic> report;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scores = (report['scores'] as Map?) ?? {};
    final fix = report['fix_first'] as Map?;
    final answers = (report['answers'] as List?) ?? const [];
    final speech = ((report['speech'] as Map?)?['feedback'] as List?) ?? const [];
    if (answers.isEmpty) {
      return const Center(child: Text('No answers were recorded in this interview.'));
    }

    // Change versus the previous scored interview (history is newest first).
    final history = ref.watch(historyProvider).value ?? const [];
    final i = history.indexWhere((h) => h.id == sessionId);
    final prev = i < 0 ? null : history.skip(i + 1).where((h) => h.overall != null).firstOrNull;
    final overall = _int(scores['overall']);
    final delta = (overall == null || prev?.overall == null) ? null : overall - prev!.overall!;

    return ListView(
      // edge to edge: keep the last button clear of the system navigation bar
      padding: EdgeInsets.fromLTRB(20, 4, 20, 28 + MediaQuery.paddingOf(context).bottom),
      children: [
        SrCard(
          child: Row(children: [
            Celebration(active: (delta ?? 0) > 0, child: ScoreRing(score: overall)),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (delta != null && delta != 0) ...[
                  ScorePill(
                    label: '${delta > 0 ? '▲' : '▼'} ${delta.abs()} since last',
                    colors: delta > 0
                        ? (fg: context.sr.good, bg: context.sr.goodSoft)
                        : (fg: context.sr.bad, bg: context.sr.badSoft),
                  ),
                  const SizedBox(height: 10),
                ],
                _SubScore('Answer', scores['answer']),
                _SubScore('Delivery', scores['delivery']),
                _SubScore('Confidence', scores['confidence']),
              ]),
            ),
          ]),
        ),
        if (fix != null) ...[
          const SizedBox(height: 14),
          SrCard(
            border: false,
            color: context.sr.primarySoft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.track_changes_rounded, size: 16, color: context.cs.primary),
                const SizedBox(width: 6),
                Eyebrow('Fix this first', color: context.cs.primary),
              ]),
              const SizedBox(height: 8),
              Text('${fix['text']}',
                  style: context.tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            ]),
          ),
        ],
        if (speech.isNotEmpty) ...[
          const SizedBox(height: 14),
          SrCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Your speech', style: context.tt.titleMedium),
              const SizedBox(height: 2),
              Text('Whole interview: total count ÷ total speaking time.',
                  style: context.tt.bodySmall),
              const SizedBox(height: 8),
              for (final item in speech) SpeechItem(item: Map<String, dynamic>.from(item as Map)),
            ]),
          ),
        ],
        const SizedBox(height: 22),
        Text('Answer by answer', style: context.tt.titleMedium),
        const SizedBox(height: 10),
        for (final a in answers) ...[
          _AnswerCard(answer: Map<String, dynamic>.from(a as Map), sessionId: sessionId),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          child: const Text('Back to home'),
        ),
      ],
    );
  }
}

class _SubScore extends StatelessWidget {
  const _SubScore(this.label, this.value);
  final String label;
  final Object? value;
  @override
  Widget build(BuildContext context) {
    final v = _int(value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(label, style: context.tt.bodySmall?.copyWith(color: context.cs.onSurface)),
          const Spacer(),
          Text('${v ?? '–'}', style: context.tt.titleSmall),
        ]),
        const SizedBox(height: 4),
        SrBar(value: (v ?? 0) / 100, color: context.sr.forScore(v).fg),
      ]),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer, required this.sessionId});
  final Map<String, dynamic> answer;
  final String sessionId;

  static const _partLabel = {
    'situation': 'Situation', 'task': 'Task', 'action': 'Action', 'result': 'Result',
    'answer_first': 'Answer first', 'explains_why': 'Explains why', 'example': 'Example',
  };

  @override
  Widget build(BuildContext context) {
    final rubric = answer['rubric'] as Map?;
    final structure = answer['structure'] as Map?;
    final ac = (answer['acoustic'] as Map?) ?? {};
    final endings = ac['endings'] as Map?;
    final enough = answer['enough_speech'] != false;
    final score = _int(answer['answer_score']);

    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Eyebrow(title),
            const SizedBox(height: 8),
            ...children,
          ]),
        );

    return SrCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          leading: ScorePill(label: '${score ?? '–'}', score: score),
          title: Text('Q${(answer['index'] as int) + 1}. ${answer['question']}',
              maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              enough
                  ? 'Delivery ${_int(answer['delivery']) ?? '–'} · '
                      'Confidence ${_int((answer['confidence'] as Map?)?['score']) ?? '–'}'
                  : '${answer['speech_summary'] ?? ''}',
              style: context.tt.bodySmall,
            ),
          ),
          children: [
            _RetrySection(sessionId: sessionId, answer: answer),
            ListenToAnswer(sessionId: sessionId, answer: answer),
            section('What you said', [
              HighlightedTranscript(text: '${answer['transcript']}'),
              const SizedBox(height: 6),
              Text('Fillers in bold, hedges underlined.', style: context.tt.bodySmall),
              if ((answer['unclear_term'] as String?)?.isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Text('🔊 "${answer['unclear_term']}" may have been unclear (the interviewer '
                    'checked it). Not counted as wrong.', style: context.tt.bodySmall),
              ],
            ]),
            if ((answer['key_mistake'] as String?)?.isNotEmpty == true)
              section('Main mistake', [
                SrCard(
                  border: false,
                  color: context.sr.badSoft,
                  padding: const EdgeInsets.all(12),
                  child: Text('${answer['key_mistake']}'),
                ),
              ]),
            if (rubric != null)
              section('Content', [
                for (final k in ['relevance', 'specifics', 'reasoning', 'correctness'])
                  if (rubric[k] != null)
                    _RubricRow(name: k, value: rubric[k] as int,
                        reason: '${(rubric['reasons'] as Map?)?[k] ?? ''}'),
              ]),
            if (structure != null)
              section(structure['type'] == 'star' ? 'Structure (STAR)' : 'Structure', [
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final e in (structure['parts'] as Map).entries)
                    _PartPill(label: _partLabel[e.key] ?? '${e.key}',
                        status: '${(e.value as Map)['status']}'),
                ]),
              ]),
            section('Speech', [
              if (!enough)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('Under 30 s, so counts instead of per-minute rates (one "uh" in 20 s '
                      'would read as 3 a minute). The whole-interview numbers include this answer.',
                      style: context.tt.bodySmall),
                ),
              for (final item in (answer['speech_feedback'] as List? ?? const []))
                SpeechItem(item: Map<String, dynamic>.from(item as Map)),
              if (endings != null && (ac['statements'] ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Sentence endings (experimental, not scored): ${endings['rising']} '
                      'rising, ${endings['falling']} falling, ${endings['flat']} flat',
                      style: context.tt.bodySmall),
                ),
            ]),
            if ((answer['better_version'] as String?)?.isNotEmpty == true)
              section('A stronger version', [
                SrCard(
                  border: false,
                  color: context.sr.surface2,
                  padding: const EdgeInsets.all(12),
                  child: Text('${answer['better_version']}'),
                ),
                const SizedBox(height: 6),
                Text('Your own facts kept; [add: …] marks a detail only you can fill in.',
                    style: context.tt.bodySmall),
              ]),
          ],
        ),
      ),
    );
  }
}

class _PartPill extends StatelessWidget {
  const _PartPill({required this.label, required this.status});
  final String label, status;
  @override
  Widget build(BuildContext context) {
    final (mark, s) = switch (status) {
      'present' => ('✓', 'good'),
      'partial' => ('~', 'close'),
      _ => ('✕', 'work'),
    };
    return ScorePill(label: '$mark  $label', colors: context.sr.forStatus(s));
  }
}

class _RubricRow extends StatelessWidget {
  const _RubricRow({required this.name, required this.value, required this.reason});
  final String name;
  final int value;
  final String reason;
  @override
  Widget build(BuildContext context) {
    final c = context.sr.forScore((value - 1) / 4 * 100);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ScorePill(label: '$value/5', colors: c),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${name[0].toUpperCase()}${name.substring(1)}', style: context.tt.titleSmall),
            if (reason.isNotEmpty) Text(reason, style: context.tt.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

/// One speech number: label + value chip in its status colour, the target, and a tip
/// when it needs work. Status comes from the backend (good / close / work / info).
class SpeechItem extends StatelessWidget {
  const SpeechItem({super.key, required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final tip = item['tip'] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // label and value share the row, but neither can squeeze the other to nothing
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: Text('${item['label']}', style: context.tt.bodyMedium)),
          const SizedBox(width: 8),
          Flexible(
            flex: 6,
            child: Align(
              alignment: Alignment.centerRight,
              child: ScorePill(label: '${item['value']}',
                  colors: context.sr.forStatus(item['status'] as String?)),
            ),
          ),
        ]),
        const SizedBox(height: 2),
        Text('Aim for ${item['target']}', style: context.tt.bodySmall),
        if (tip != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(tip, style: context.tt.bodySmall?.copyWith(color: context.cs.onSurface)),
          ),
      ]),
    );
  }
}

/// Transcript with fillers in bold and hedges underlined (PRD US-4.3 AC1).
class HighlightedTranscript extends StatelessWidget {
  const HighlightedTranscript({super.key, required this.text});
  final String text;

  static final _pattern = RegExp(
    r"\b(u+m+|u+h+m*|e+r+m*|a+h+|h+m+)\b|\b(i think|maybe|kind of|sort of|i guess|probably|"
    r"i'm not sure|i don't know|i believe|i feel like|perhaps)\b",
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in _pattern.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      final isFiller = m.group(1) != null;
      spans.add(TextSpan(
        text: m.group(0),
        style: isFiller
            ? TextStyle(fontWeight: FontWeight.bold, color: context.sr.warn)
            : const TextStyle(decoration: TextDecoration.underline),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(TextSpan(style: DefaultTextStyle.of(context).style, children: spans));
  }
}

/// "Retry this answer" + the latest retry's score versus the original (PRD F5).
class _RetrySection extends ConsumerStatefulWidget {
  const _RetrySection({required this.sessionId, required this.answer});
  final String sessionId;
  final Map<String, dynamic> answer;
  @override
  ConsumerState<_RetrySection> createState() => _RetrySectionState();
}

class _RetrySectionState extends ConsumerState<_RetrySection> {
  late Future<({String? turnId, List<Map<String, dynamic>> retries, Map<String, Object?>? session})>
      _data = _load();

  Future<({String? turnId, List<Map<String, dynamic>> retries, Map<String, Object?>? session})>
      _load() async {
    final repo = await ref.read(sessionRepositoryProvider.future);
    final turnId = await repo.turnIdFor(widget.sessionId, widget.answer);
    return (
      turnId: turnId,
      retries: turnId == null ? <Map<String, dynamic>>[] : await repo.retriesOf(turnId),
      session: await repo.session(widget.sessionId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _data,
      builder: (context, snap) {
        final d = snap.data;
        if (d == null || d.turnId == null || d.session == null) return const SizedBox.shrink();
        final latest = d.retries.isEmpty ? null : d.retries.first;
        final before = _int(widget.answer['answer_score']);
        final after = _int(latest?['answer_score']);
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(
              child: latest == null
                  ? Text('Not happy with it? Answer again and compare.', style: context.tt.bodySmall)
                  : Text('Latest retry: ${after ?? '–'} (was ${before ?? '–'})'
                      '${d.retries.length > 1 ? ' · ${d.retries.length} retries' : ''}',
                      style: context.tt.bodySmall?.copyWith(
                          color: (after ?? 0) > (before ?? 0) ? context.sr.good : null,
                          fontWeight: FontWeight.w600)),
            ),
            TextButton.icon(
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: Text(latest == null ? 'Retry' : 'Retry again'),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => RetryScreen(
                    original: widget.answer,
                    target: RetryTarget(
                      sessionId: widget.sessionId,
                      turnId: d.turnId!,
                      question: '${widget.answer['question']}',
                      questionType: '${widget.answer['question_type'] ?? 'technical'}',
                      role: d.session!['role'] as String,
                      level: d.session!['level'] as String,
                    ),
                  ),
                ));
                if (mounted) setState(() => _data = _load());
              },
            ),
          ]),
        );
      },
    );
  }
}
