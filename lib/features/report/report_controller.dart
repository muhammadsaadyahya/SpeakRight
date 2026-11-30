import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/api/key_headers.dart';
import 'analysis_queue.dart';

/// Loads or builds the report for one session (PRD F4).
///
/// 1. Already saved on the phone? Show it (works offline, PRD US-4.4).
/// 2. Otherwise wait for the background pitch/volume analysis of the last answers,
///    send the answers (text + word timings + acoustic features, never audio) to
///    /v1/report with only the report keys, save the result, show it.
class ReportController extends AsyncNotifier<Map<String, dynamic>> {
  ReportController(this.sessionId);
  final String sessionId;

  @override
  Future<Map<String, dynamic>> build() async {
    // Read every dependency before the first await: the screen may close mid-build.
    final repoF = ref.read(sessionRepositoryProvider.future);
    final apiF = ref.read(apiClientProvider.future);
    final queue = ref.read(analysisQueueProvider);
    final keys = ref.read(keyHeadersProvider);
    final repo = await repoF;
    final session = await repo.session(sessionId);
    if (session == null) throw StateError('Session not found');
    final saved = session['report_json'] as String?;
    if (saved != null) {
      final r = Map<String, dynamic>.from(jsonDecode(saved) as Map);
      // Reports saved before speech targets/tips existed are rebuilt once.
      final answers = r['answers'] as List? ?? const [];
      // (or before whole-interview pooled speech numbers).
      final old = answers.isNotEmpty && !r.containsKey('speech');
      if (!old) return r;
    }

    await queue.done(sessionId);
    final turns = await repo.turnsOf(sessionId);
    final engine = session['engine_state'] == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(session['engine_state'] as String) as Map);
    // The interviewer stored "did you mean X?" terms on each user answer in its state.
    final userItems = [
      for (final h in (engine['history'] as List? ?? const []))
        if (h is Map && h['speaker'] == 'user') h,
    ];
    final unclear = [for (final h in userItems) h['unclear_term'] as String?];
    // the topic each answer was about: puzzles get their verified solution in the report
    final topics = [for (final h in userItems) h['topic'] as String?];

    final answers = <Map<String, dynamic>>[];
    var u = 0;
    for (final t in turns) {
      final text = (t['transcript_text'] as String? ?? '').trim();
      if (text.isEmpty) continue;
      answers.add({
        'id': t['id'], // echoed back so a Retry is saved under this answer
        'question': t['question_text'],
        'question_type': t['question_type'] ?? 'technical',
        'transcript': {
          'text': text,
          'words': t['words_json'] == null ? [] : jsonDecode(t['words_json'] as String),
          'segments': t['segments_json'] == null ? [] : jsonDecode(t['segments_json'] as String),
          'duration_s': ((t['duration_ms'] as int?) ?? 0) / 1000,
        },
        'acoustic': t['acoustic_json'] == null ? null : jsonDecode(t['acoustic_json'] as String),
        'unclear_term': u < unclear.length ? unclear[u] : null,
        'topic_id': u < topics.length ? topics[u] : null,
      });
      u++;
    }

    final api = await apiF;
    final headers = await keys.forCaps([Capability.reportLlm, Capability.reportLlmFallback]);
    final report = await api.report(
      role: session['role'] as String,
      level: session['level'] as String,
      mode: (engine['mode'] as String?) ?? 'general',
      answers: answers,
      headers: headers,
    );
    await repo.saveReport(sessionId, report);
    ref.invalidate(historyProvider); // Home and History show the new score
    return report;
  }

  Future<void> retry() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }
}

final reportControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ReportController, Map<String, dynamic>, String>(ReportController.new);
