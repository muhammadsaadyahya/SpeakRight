import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../../core/api/key_headers.dart';
import '../../core/permissions/mic_permission.dart';
import '../../core/platform/screen_awake.dart';
import '../interview/interview_controller.dart' show micPermissionProvider, recordingsDirProvider;
import '../interview/mic/answer_recorder.dart';
import '../interview/mic/mic_stream.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/listening_indicator.dart';
import '../../providers/tts/tts_provider.dart';

enum RetryPhase { ready, speaking, listening, analysing, done, error }

class RetryState {
  const RetryState({
    this.phase = RetryPhase.ready,
    this.prob = 0,
    this.turnState = TurnState.idle,
    this.result,
    this.error,
  });
  final RetryPhase phase;
  final double prob;
  final TurnState turnState;
  final Map<String, dynamic>? result; // the new per-answer object
  final ApiException? error;

  MicPhase get micPhase => switch (phase) {
        RetryPhase.speaking => MicPhase.interviewerSpeaking,
        RetryPhase.listening => MicPhase.listening,
        RetryPhase.analysing => MicPhase.thinking,
        _ => MicPhase.idle,
      };

  RetryState copyWith({RetryPhase? phase, double? prob, TurnState? turnState,
          Map<String, dynamic>? result, ApiException? error}) =>
      RetryState(
        phase: phase ?? this.phase,
        prob: prob ?? this.prob,
        turnState: turnState ?? this.turnState,
        result: result ?? this.result,
        error: error,
      );
}

/// What is being retried: one answer from a saved report.
class RetryTarget {
  const RetryTarget({
    required this.sessionId,
    required this.turnId,
    required this.question,
    required this.questionType,
    required this.role,
    required this.level,
  });
  final String sessionId, turnId, question, questionType, role, level;
}

/// Retry an answer (PRD F5): the question is spoken again, the same end-of-turn rules
/// apply, no follow-ups, and the result is saved under the original answer (the
/// interview's headline scores don't change).
class RetryController extends Notifier<RetryState> {
  MicStream? _mic;
  AnswerRecorder? _rec;
  RetryTarget? _target;
  TtsProvider? _tts; // kept: providers can't be read while this one is being disposed

  @override
  RetryState build() {
    ref.onDispose(_cleanup);
    return const RetryState();
  }

  Future<void> start(RetryTarget target) async {
    if (state.phase != RetryPhase.ready && state.phase != RetryPhase.error &&
        state.phase != RetryPhase.done) {
      return;
    }
    _target = target;
    state = const RetryState(phase: RetryPhase.speaking);
    final settings = await ref.read(settingsProvider.future);
    if (await ref.read(micPermissionProvider)() != MicPermissionResult.granted) {
      return _fail(ApiException('MIC_PERMISSION', 'SpeakRight needs the microphone to hear your answer.'));
    }
    _mic ??= ref.read(micStreamFactoryProvider)();
    _rec ??= AnswerRecorder(_mic!);
    await ScreenAwake.set(true);
    await _mic!.open();
    if (!ref.mounted) return;
    _tts = ref.read(ttsProvider);
    await _tts!.speak(target.question, voice: settings.voice, rate: settings.ttsRate);
    if (!ref.mounted) return;

    final docs = await ref.read(recordingsDirProvider)();
    final repo = await ref.read(sessionRepositoryProvider.future);
    final rel = p.join('recordings', target.sessionId, '${target.turnId}_retry_${repo.newId()}.wav');
    state = state.copyWith(phase: RetryPhase.listening, turnState: TurnState.waitingForSpeech);
    var frames = 0;
    final rec = await _rec!.listen(
      wavPath: p.join(docs, rel),
      config: TurnDetectorConfig(silenceMs: settings.silenceMs),
      onFrame: (ts, prob, db, elapsed) {
        if (++frames % 3 == 0 && ref.mounted) state = state.copyWith(prob: prob, turnState: ts);
      },
    );
    await _closeMic();
    if (!ref.mounted || rec.cancelled) return;
    if (!rec.heardSpeech) {
      await AnswerRecorder.deleteIfExists(rec.path);
      return _fail(ApiException('NO_SPEECH', "We didn't hear an answer. Try again when you're ready."));
    }
    await _evaluate(rec, rel);
  }

  Future<void> _evaluate(RecordedAnswer rec, String rel) async {
    final t = _target!;
    state = state.copyWith(phase: RetryPhase.analysing);
    try {
      final api = await ref.read(apiClientProvider.future);
      final headers = await ref
          .read(keyHeadersProvider)
          .forCaps([Capability.stt, Capability.reportLlm, Capability.reportLlmFallback]);
      final resp = await api.evaluateAnswer(
        wavPath: rec.path,
        question: t.question,
        questionType: t.questionType,
        role: t.role,
        level: t.level,
        headers: headers,
        speechRegions: rec.speechRegions,
      );
      final answer = Map<String, dynamic>.from(resp['answer'] as Map);
      final repo = await ref.read(sessionRepositoryProvider.future);
      final dropped = await repo.saveRetry(
          turnId: t.turnId, audioPath: rel, transcriptText: '${answer['transcript']}', result: answer);
      final docs = await ref.read(recordingsDirProvider)();
      for (final d in dropped) {
        final f = File(p.join(docs, d));
        if (await f.exists()) await f.delete();
      }
      if (ref.mounted) state = state.copyWith(phase: RetryPhase.done, result: answer);
    } on ApiException catch (e) {
      _fail(e);
    }
  }

  void done() => _rec?.done();

  void _fail(ApiException e) {
    if (ref.mounted) state = state.copyWith(phase: RetryPhase.error, error: e);
  }

  Future<void> _closeMic() async {
    await _mic?.close();
    _mic = null;
    _rec = null;
    await ScreenAwake.set(false);
  }

  void _cleanup() {
    _rec?.cancel();
    unawaited(_closeMic());
    unawaited(_tts?.stop());
  }
}

final retryControllerProvider =
    NotifierProvider.autoDispose<RetryController, RetryState>(RetryController.new);
