import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../../core/api/key_headers.dart';
import '../../core/permissions/mic_permission.dart';
import '../../core/platform/screen_awake.dart';
import '../../providers/tts/tts_provider.dart';
import '../interview/interview_controller.dart' show micPermissionProvider, recordingsDirProvider;
import '../interview/mic/answer_recorder.dart';
import '../interview/mic/mic_stream.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/listening_indicator.dart';
import 'tech_repository.dart';

enum TechPhase { ready, speaking, listening, analysing, feedback, error }

class TechPracticeState {
  const TechPracticeState({this.phase = TechPhase.ready, this.prob = 0,
      this.turnState = TurnState.idle, this.result, this.error});
  final TechPhase phase;
  final double prob;
  final TurnState turnState;

  /// The /v1/tech/answer body of the latest attempt.
  final Map<String, dynamic>? result;
  final ApiException? error;

  bool get busy => phase == TechPhase.speaking || phase == TechPhase.listening || phase == TechPhase.analysing;

  MicPhase get micPhase => switch (phase) {
        TechPhase.speaking => MicPhase.interviewerSpeaking,
        TechPhase.listening => MicPhase.listening,
        TechPhase.analysing => MicPhase.thinking,
        _ => MicPhase.idle,
      };

  TechPracticeState copyWith({TechPhase? phase, double? prob, TurnState? turnState,
          Map<String, dynamic>? result, ApiException? error}) =>
      TechPracticeState(
        phase: phase ?? this.phase,
        prob: prob ?? this.prob,
        turnState: turnState ?? this.turnState,
        result: result ?? this.result,
        error: error,
      );
}

/// One technical question: the interviewer voice reads it → you answer (same end-of-answer
/// rules as the interview) → checklist feedback, saved as an attempt (mastery). The audio
/// file is deleted right after the check.
class TechPracticeController extends Notifier<TechPracticeState> {
  MicStream? _mic;
  AnswerRecorder? _rec;
  TtsProvider? _tts;

  @override
  TechPracticeState build() {
    ref.onDispose(_cleanup);
    return const TechPracticeState();
  }

  Future<void> answer({required String areaId, required String topicId,
      required Map<String, dynamic> question}) async {
    if (state.busy) return;
    state = state.copyWith(phase: TechPhase.speaking);
    final settings = await ref.read(settingsProvider.future);
    if (await ref.read(micPermissionProvider)() != MicPermissionResult.granted) {
      return _fail(ApiException('MIC_PERMISSION', 'SpeakRight needs the microphone to hear you.'));
    }
    _mic ??= ref.read(micStreamFactoryProvider)();
    _rec ??= AnswerRecorder(_mic!);
    await ScreenAwake.set(true);
    await _mic!.open();
    if (!ref.mounted) return;
    _tts = ref.read(ttsProvider);
    await _tts!.speak(question['q'] as String, voice: settings.voice, rate: settings.ttsRate);
    if (!ref.mounted) return;

    final docs = await ref.read(recordingsDirProvider)();
    final repo = await ref.read(sessionRepositoryProvider.future);
    final path = p.join(docs, 'recordings', 'practice', '${repo.newId()}.wav');
    state = state.copyWith(phase: TechPhase.listening, turnState: TurnState.waitingForSpeech);
    var frames = 0;
    final rec = await _rec!.listen(
      wavPath: path,
      config: TurnDetectorConfig(silenceMs: settings.silenceMs),
      onFrame: (ts, prob, db, elapsed) {
        if (++frames % 3 == 0 && ref.mounted) state = state.copyWith(prob: prob, turnState: ts);
      },
    );
    await _closeMic();
    if (!ref.mounted || rec.cancelled) return;
    if (!rec.heardSpeech) {
      await AnswerRecorder.deleteIfExists(rec.path);
      return _fail(ApiException('NO_SPEECH', "We didn't hear you. Try again when you're ready."));
    }

    state = state.copyWith(phase: TechPhase.analysing);
    try {
      final api = await ref.read(apiClientProvider.future);
      final keys = ref.read(keyHeadersProvider);
      final result = await api.techAnswer(
        wavPath: rec.path,
        areaId: areaId,
        topicId: topicId,
        questionId: question['id'] as String,
        headers: await keys.forCaps([Capability.stt, Capability.reportLlm, Capability.reportLlmFallback]),
        speechRegions: rec.speechRegions,
      );
      await (await ref.read(techRepositoryProvider.future)).saveAttempt(
          areaId: areaId, topicId: topicId, questionId: question['id'] as String,
          depth: question['depth'] as String, result: result);
      if (ref.mounted) state = state.copyWith(phase: TechPhase.feedback, result: result);
    } on ApiException catch (e) {
      _fail(e);
    } finally {
      await AnswerRecorder.deleteIfExists(rec.path); // practice audio isn't kept
    }
  }

  /// Show a saved result again (opening a question you already answered).
  void showSaved(Map<String, dynamic> result) {
    if (!state.busy) state = TechPracticeState(phase: TechPhase.feedback, result: result);
  }

  void done() => _rec?.done();

  void _fail(ApiException e) {
    if (ref.mounted) state = state.copyWith(phase: TechPhase.error, error: e);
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

/// One state per question screen (keyed by an object the screen creates).
final techPracticeProvider = NotifierProvider.autoDispose
    .family<TechPracticeController, TechPracticeState, Object>((_) => TechPracticeController());
