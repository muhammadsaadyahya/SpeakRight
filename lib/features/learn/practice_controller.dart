import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../../core/api/key_headers.dart';
import '../../core/permissions/mic_permission.dart';
import '../../core/platform/screen_awake.dart';
import '../../core/stt/device_stt.dart' show fillerPrompt;
import '../../providers/tts/line_speaker.dart';
import '../interview/interview_controller.dart' show micPermissionProvider, recordingsDirProvider;
import '../interview/mic/answer_recorder.dart';
import '../interview/mic/mic_stream.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/listening_indicator.dart';
import 'learn_content.dart';

enum PracticePhase { ready, speaking, listening, analysing, feedback, error }

class PracticeState {
  const PracticeState({
    this.phase = PracticePhase.ready,
    this.prob = 0,
    this.turnState = TurnState.idle,
    this.attempts = const [],
    this.error,
    this.onHold = false,
    this.voiceNote,
  });
  final PracticePhase phase;
  final double prob;
  final TurnState turnState;

  /// One result per attempt, oldest first: the /v1/practice/speech body for speech
  /// drills, or the per-answer object from /v1/answers/evaluate.
  final List<Map<String, dynamic>> attempts;
  final ApiException? error;

  /// Press and hold to think: silence won't end the answer while held.
  final bool onHold;

  /// Why the phone voice is reading instead of the Gemini voice (null = all fine).
  final String? voiceNote;

  MicPhase get micPhase => switch (phase) {
        PracticePhase.speaking => MicPhase.interviewerSpeaking,
        PracticePhase.listening => MicPhase.listening,
        PracticePhase.analysing => MicPhase.thinking,
        _ => MicPhase.idle,
      };

  PracticeState copyWith({PracticePhase? phase, double? prob, TurnState? turnState,
          List<Map<String, dynamic>>? attempts, ApiException? error, bool? onHold,
          String? voiceNote}) =>
      PracticeState(
        phase: phase ?? this.phase,
        prob: prob ?? this.prob,
        turnState: turnState ?? this.turnState,
        attempts: attempts ?? this.attempts,
        error: error,
        onHold: onHold ?? this.onHold,
        voiceNote: voiceNote ?? this.voiceNote,
      );
}

/// One Learn practice round: speak the task → record (same end-of-answer rules as the
/// interview) → feedback → try again → compare. Recordings are deleted right after
/// analysis; attempts live only while the screen is open.
class PracticeController extends Notifier<PracticeState> {
  MicStream? _mic;
  AnswerRecorder? _rec;
  LineSpeaker? _voice; // kept: providers can't be read while this one is disposed

  @override
  PracticeState build() {
    ref.onDispose(_cleanup);
    return const PracticeState();
  }

  Future<void> attempt(Practice practice, String prompt) async {
    if (state.phase != PracticePhase.ready && state.phase != PracticePhase.feedback &&
        state.phase != PracticePhase.error) {
      return;
    }
    state = state.copyWith(phase: PracticePhase.speaking);
    final settings = await ref.read(settingsProvider.future);
    if (await ref.read(micPermissionProvider)() != MicPermissionResult.granted) {
      return _fail(ApiException('MIC_PERMISSION', 'SpeakRight needs the microphone to hear you.'));
    }
    _mic ??= ref.read(micStreamFactoryProvider)();
    _rec ??= AnswerRecorder(_mic!);
    await ScreenAwake.set(true);
    await _mic!.open();
    if (!ref.mounted) return;
    _voice ??= lineSpeakerFor(ref, settings);
    // read: the text is on screen, so only a short cue; repeat/answer: say the line/question
    final say = practice.format == ExerciseFormat.read ? 'Read the text when you are ready.' : prompt;
    await _voice!.speak(say);
    if (!ref.mounted) return;

    final docs = await ref.read(recordingsDirProvider)();
    final repo = await ref.read(sessionRepositoryProvider.future);
    final path = p.join(docs, 'recordings', 'practice', '${repo.newId()}.wav');
    state = state.copyWith(phase: PracticePhase.listening, turnState: TurnState.waitingForSpeech,
        onHold: false, voiceNote: _voice!.note);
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
    state = state.copyWith(onHold: false);
    if (!rec.heardSpeech) {
      await AnswerRecorder.deleteIfExists(rec.path);
      return _fail(ApiException('NO_SPEECH', "We didn't hear you. Try again when you're ready."));
    }

    state = state.copyWith(phase: PracticePhase.analysing);
    try {
      final api = await ref.read(apiClientProvider.future);
      final keys = ref.read(keyHeadersProvider);
      final speech = practice.kind == PracticeKind.speech;
      // Reading practice: NOT prompted with the text, or Whisper would "hear" skipped words.
      final reading = speech && practice.format != ExerciseFormat.answer;
      // On-phone Whisper (if on): Groq isn't needed; the audio still goes up for pitch.
      final phone = await phoneTranscriptFor(
          ref, settings, rec.path, reading ? fillerPrompt : '$prompt $fillerPrompt');
      final Map<String, dynamic> result;
      if (speech) {
        result = await api.practiceSpeech(
          wavPath: rec.path,
          prompt: prompt,
          phoneTranscript: phone,
          headers: await keys.forCaps([if (phone == null) Capability.stt]),
          speechRegions: rec.speechRegions,
          // read / repeat: the exact text, so reading accuracy can be checked
          referenceText: practice.format == ExerciseFormat.answer ? '' : prompt.replaceAll('/', ''),
        );
      } else {
        final resp = await api.evaluateAnswer(
          wavPath: rec.path,
          question: prompt,
          questionType: practice.track.questionType,
          role: settings.lastRole,
          level: settings.lastLevel,
          headers: await keys.forCaps(
              [if (phone == null) Capability.stt, Capability.reportLlm, Capability.reportLlmFallback]),
          speechRegions: rec.speechRegions,
          phoneTranscript: phone,
        );
        result = Map<String, dynamic>.from(resp['answer'] as Map);
      }
      if (ref.mounted) {
        state = state.copyWith(phase: PracticePhase.feedback, attempts: [...state.attempts, result]);
      }
    } on ApiException catch (e) {
      _fail(e);
    } finally {
      await AnswerRecorder.deleteIfExists(rec.path); // practice audio isn't kept
    }
  }

  void done() => _rec?.done();

  /// Press and hold anywhere on the listening area while you think (as in the interview).
  void setHold(bool on) {
    if (state.phase != PracticePhase.listening || _rec == null || state.onHold == on) return;
    _rec!.setHold(on);
    state = state.copyWith(onHold: on);
  }

  /// New prompt: forget the attempts.
  void reset() => state = const PracticeState();

  void _fail(ApiException e) {
    if (ref.mounted) state = state.copyWith(phase: PracticePhase.error, error: e);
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
    unawaited(_voice?.stop());
  }
}

/// One state PER practice screen (keyed by an object the screen creates), so opening
/// "Next level" starts clean instead of showing the previous level's attempts.
final practiceControllerProvider = NotifierProvider.autoDispose
    .family<PracticeController, PracticeState, Object>((_) => PracticeController());
