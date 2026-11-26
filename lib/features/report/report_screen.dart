import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import 'report_controller.dart';

/// The feedback report (PRD F4). Functional layout; the visual design pass comes
/// after week 3 (owner decision).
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
        data: (r) => _ReportView(report: r),
      ),
    );
  }
}

class _Analysing extends StatelessWidget {
  const _Analysing();
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Analysing your answers…', textAlign: TextAlign.center),
            SizedBox(height: 4),
            Text('Checking content, structure, pace, fillers and confidence. Up to a minute.',
                textAlign: TextAlign.center),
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
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ]),
        ),
      );
}

int? _int(Object? v) => v == null ? null : (v as num).round();

class _ReportView extends StatelessWidget {
  const _ReportView({required this.report});
  final Map<String, dynamic> report;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scores = (report['scores'] as Map?) ?? {};
    final fix = report['fix_first'] as Map?;
    final answers = (report['answers'] as List?) ?? const [];
    if (answers.isEmpty) {
      return const Center(child: Text('No answers were recorded in this interview.'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Column(children: [
            Text('Overall', style: t.titleMedium),
            Text('${_int(scores['overall']) ?? '–'}', style: t.displayMedium),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          _ScoreChip('Answer quality', scores['answer'], 'Correct, relevant, specific, structured'),
          _ScoreChip('Delivery', scores['delivery'], 'Pace, pauses, pitch variation, fillers'),
          _ScoreChip('Confidence', scores['confidence'], 'Fillers, hedging, pauses, trailing off'),
        ]),
        if (fix != null) ...[
          const SizedBox(height: 16),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('🎯 Fix this first', style: t.titleMedium),
                const SizedBox(height: 6),
                Text('${fix['text']}', style: t.bodyLarge),
              ]),
            ),
          ),
        ],
        if (((report['speech'] as Map?)?['feedback'] as List?)?.isNotEmpty == true) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Your speech, whole interview', style: t.titleMedium),
                Text('All answers together: total count ÷ total speaking time.', style: t.labelSmall),
                const SizedBox(height: 6),
                for (final item in (report['speech'] as Map)['feedback'] as List)
                  SpeechItem(item: Map<String, dynamic>.from(item as Map)),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text('Answer by answer', style: t.titleMedium),
        for (final a in answers) _AnswerCard(answer: Map<String, dynamic>.from(a as Map)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          child: const Text('Back to home'),
        ),
      ],
    );
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip(this.label, this.value, this.meaning);
  final String label;
  final Object? value;
  final String meaning;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Tooltip(
        message: meaning,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Column(children: [
              Text('${_int(value) ?? '–'}', style: t.headlineSmall),
              Text(label, style: t.labelMedium, textAlign: TextAlign.center),
            ]),
          ),
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer});
  final Map<String, dynamic> answer;

  static const _partLabel = {
    'situation': 'Situation', 'task': 'Task', 'action': 'Action', 'result': 'Result',
    'answer_first': 'Answer first', 'explains_why': 'Explains why', 'example': 'Example',
  };
  static const _statusIcon = {'present': '✅', 'partial': '⚠️', 'missing': '❌'};

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ac = (answer['acoustic'] as Map?) ?? {};
    final rubric = answer['rubric'] as Map?;
    final structure = answer['structure'] as Map?;
    final conf = (answer['confidence'] as Map?) ?? {};
    final endings = ac['endings'] as Map?;
    final enough = answer['enough_speech'] != false;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ExpansionTile(
        title: Text('Q${(answer['index'] as int) + 1}. ${answer['question']}',
            maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(enough
            ? 'Answer ${_int(answer['answer_score']) ?? '–'} · '
                'Delivery ${_int(answer['delivery']) ?? '–'} · Confidence ${_int(conf['score']) ?? '–'}'
            : 'Answer ${_int(answer['answer_score']) ?? '–'} · ${answer['speech_summary'] ?? ''}'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What you said', style: t.labelLarge),
          const SizedBox(height: 4),
          HighlightedTranscript(text: '${answer['transcript']}'),
          const SizedBox(height: 4),
          Text('Fillers in bold, hedges underlined.', style: t.labelSmall),
          if ((answer['unclear_term'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text('🔊 "${answer['unclear_term']}" may have been unclear (the interviewer checked it). '
                'This is not counted as wrong.'),
          ],
          if ((answer['key_mistake'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Text('Main mistake', style: t.labelLarge),
            Text('${answer['key_mistake']}'),
          ],
          if (rubric != null) ...[
            const SizedBox(height: 12),
            Text('Content', style: t.labelLarge),
            for (final k in ['relevance', 'specifics', 'reasoning', 'correctness'])
              if (rubric[k] != null)
                Text('• ${k[0].toUpperCase()}${k.substring(1)}: ${rubric[k]}/5, '
                    '${(rubric['reasons'] as Map?)?[k] ?? ''}'),
          ],
          if (structure != null) ...[
            const SizedBox(height: 12),
            Text(structure['type'] == 'star' ? 'Structure (STAR)' : 'Structure', style: t.labelLarge),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final e in (structure['parts'] as Map).entries)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${_statusIcon[(e.value as Map)['status']] ?? ''} '
                      '${_partLabel[e.key] ?? e.key}'),
                ),
            ]),
          ],
          const SizedBox(height: 12),
          Text('Speech', style: t.labelLarge),
          if (!enough)
            Text('Under 30 s, so counts instead of per-minute rates (one "uh" in 20 s would '
                'read as 3 a minute). The whole-interview numbers above include this answer.',
                style: t.labelSmall),
          ...[
            for (final item in (answer['speech_feedback'] as List? ?? const []))
              SpeechItem(item: Map<String, dynamic>.from(item as Map)),
            if (endings != null && (ac['statements'] ?? 0) > 0)
              Text('Sentence endings (experimental, not scored): ${endings['rising']} rising, '
                  '${endings['falling']} falling, ${endings['flat']} flat',
                  style: t.labelSmall),
          ],
          if ((answer['better_version'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Text('A stronger version', style: t.labelLarge),
            Text('${answer['better_version']}'),
            Text('Your own facts kept; [add: …] marks a detail only you can fill in.',
                style: t.labelSmall),
          ],
        ],
      ),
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
            ? const TextStyle(fontWeight: FontWeight.bold)
            : const TextStyle(decoration: TextDecoration.underline),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(TextSpan(style: DefaultTextStyle.of(context).style, children: spans));
  }
}

/// One speech number: value vs target, a mark, and a tip when it needs work.
class SpeechItem extends StatelessWidget {
  const SpeechItem({super.key, required this.item});
  final Map<String, dynamic> item;

  static const _mark = {'good': '✅', 'close': '🟡', 'work': '⚠️', 'info': '•'};

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tip = item['tip'] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${_mark[item['status']] ?? ''} ${item['label']}: ${item['value']}'),
        Padding(
          padding: const EdgeInsets.only(left: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Aim for ${item['target']}', style: t.labelSmall),
            if (tip != null) Text(tip, style: t.bodySmall),
          ]),
        ),
      ]),
    );
  }
}
