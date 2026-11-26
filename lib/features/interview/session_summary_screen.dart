import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

final _turnsProvider = FutureProvider.autoDispose.family<List<Map<String, Object?>>, String>(
    (ref, id) async => (await ref.watch(sessionRepositoryProvider.future)).turnsOf(id));

/// End of interview (week 2): questions, your transcripts and reply times.
/// The scored report arrives in week 3.
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turns = ref.watch(_turnsProvider(sessionId));
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Interview finished')),
      body: turns.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load the session: $e')),
        data: (rows) {
          final lat = [for (final r in rows) if (r['latency_ms'] != null) r['latency_ms'] as int];
          lat.sort();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('${rows.length} answers saved on this phone.', style: t.titleMedium),
              if (lat.isNotEmpty)
                Text('Interviewer reply time: median ${(lat[lat.length ~/ 2] / 1000).toStringAsFixed(1)} s, '
                    'slowest ${(lat.last / 1000).toStringAsFixed(1)} s'),
              const SizedBox(height: 8),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Your scored feedback report (structure, fillers, pace, confidence) '
                      'is coming in the next version.'),
                ),
              ),
              const SizedBox(height: 8),
              for (final r in rows) ...[
                Text('Q${(r['idx'] as int) + 1}. ${r['question_text']}', style: t.titleSmall),
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
                  child: Text((r['transcript_text'] as String?)?.isNotEmpty == true
                      ? '${r['transcript_text']}'
                      : '(no answer)'),
                ),
                Text(
                  'Answer ${((r['duration_ms'] as int? ?? 0) / 1000).toStringAsFixed(0)} s'
                  '${r['latency_ms'] != null ? ' · reply in ${((r['latency_ms'] as int) / 1000).toStringAsFixed(1)} s' : ''}',
                  style: t.labelSmall,
                ),
                const Divider(),
              ],
              FilledButton(
                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('Back to home'),
              ),
            ],
          );
        },
      ),
    );
  }
}
