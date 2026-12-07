import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../../core/api/voice_stream.dart';
import '../../providers/tts/pcm_voice_player.dart';
import '../settings/voice_catalog.dart';
import '../../core/api/key_headers.dart';
import '../../core/db/session_repository.dart';
import '../../core/permissions/mic_permission.dart';
import '../../core/platform/screen_awake.dart';
import '../../core/settings/app_settings.dart';
import '../../core/storage/document_store.dart';
import '../../core/stt/device_stt.dart' show fillerPrompt;
import '../../providers/tts/tts_provider.dart';
import '../report/analysis_queue.dart';
import 'mic/answer_recorder.dart';
import 'mic/mic_stream.dart';
import 'turn_detector.dart';
import 'widgets/listening_indicator.dart';

enum InterviewPhase { idle, starting, interviewerSpeaking, listening, thinking, ended, error }

class ChatLine {
  const ChatLine(this.fromAi, this.text);
  final bool fromAi;
  final String text;
}

class InterviewUiState {
  const InterviewUiState({
    this.phase = InterviewPhase.idle,
    this.lengthMin = 15,
    this.lines = const [],
    this.currentQuestion = '',
    this.coachNote,
    this.onHold = false,
    this.elapsedMs = 0,
    this.prob = 0,
    this.turnState = TurnState.idle,
    this.nearMax = false,
    this.backupNote,
    this.error,
    this.canRetry = false,
    this.answers = 0,
    this.lastLatencyMs,
    this.sessionId,
  });

  final InterviewPhase phase;
  final int lengthMin;
  final List<ChatLine> lines;
  final String currentQuestion;

  /// "Take your time…" shown UNDER the question, so the question stays on screen.
  final String? coachNote;

  /// "Need time" is on: silence won't end the answer.
  final bool onHold;
  final int elapsedMs;
  final double prob;
  final TurnState turnState;
  final bool nearMax;
  final String? backupNote;
  final ApiException? error;
  final bool canRetry;
  final int answers;
  final int? lastLatencyMs;
  final String? sessionId;

  MicPhase get micPhase => switch (phase) {
        InterviewPhase.listening => MicPhase.listening,
        InterviewPhase.interviewerSpeaking => MicPhase.interviewerSpeaking,
        InterviewPhase.thinking || InterviewPhase.starting => MicPhase.thinking,
        _ => MicPhase.idle,
      };

  InterviewUiState copyWith({
    InterviewPhase? phase,
    int? lengthMin,
    List<ChatLine>? lines,
    String? currentQuestion,
    String? coachNote,
    bool clearCoachNote = false,
    bool? onHold,
    int? elapsedMs,
    double? prob,
    TurnState? turnState,
    bool? nearMax,
    String? backupNote,
    bool clearBackupNote = false,
    ApiException? error,
    bool clearError = false,
    bool? canRetry,
    int? answers,
    int? lastLatencyMs,
    String? sessionId,
  }) =>
      InterviewUiState(
        phase: phase ?? this.phase,
        lengthMin: lengthMin ?? this.lengthMin,
        lines: lines ?? this.lines,
        currentQuestion: currentQuestion ?? this.currentQuestion,
        coachNote: clearCoachNote ? null : (coachNote ?? this.coachNote),
        onHold: onHold ?? this.onHold,
        elapsedMs: elapsedMs ?? this.elapsedMs,
        prob: prob ?? this.prob,
        turnState: turnState ?? this.turnState,
        nearMax: nearMax ?? this.nearMax,
        backupNote: clearBackupNote ? null : (backupNote ?? this.backupNote),
        error: clearError ? null : (error ?? this.error),
        canRetry: canRetry ?? this.canRetry,
        answers: answers ?? this.answers,
        lastLatencyMs: lastLatencyMs ?? this.lastLatencyMs,
        sessionId: sessionId ?? this.sessionId,
      );
}

/// Banner text when the backup interviewer answered. [primary] = the provider the user
/// picked (Gemini in "Deep Gemini", otherwise Groq). Bug fixed in week 2: it always
/// said "Groq was busy", even when Gemini was the one that failed.
String backupNoteText({required String primary, required String warning}) {
  if (warning.endsWith('KEY_INVALID')) {
    return 'Backup interviewer in use: $primary rejected your key. Fix it in Settings.';
  }
  final backup = primary == 'Gemini' ? 'the Thorough (Groq) interviewer' : 'the backup interviewer';
  final why = warning.endsWith('RATE_LIMITED') ? 'hit its rate limit' : 'was busy or slow';
  return '$primary $why, so $backup answered this question.';
}

/// Where WAV files go: <app documents>/recordings/<session>/<turn>.wav (TRD §9).
typedef RecordingsDir = Future<String> Function();

final recordingsDirProvider = Provider<RecordingsDir>((ref) => () async =>
    (await getApplicationDocumentsDirectory()).path);

/// Asks for the mic permission (permission_handler). A provider so tests can fake it.
final micPermissionProvider =
    Provider<Future<MicPermissionResult> Function()>((ref) => ensureMicPermission);

final interviewControllerProvider =
    NotifierProvider.autoDispose<InterviewController, InterviewUiState>(InterviewController.new);

/// Runs the live interview loop (TRD §4.1):
///   AI speaks (mic paused) → mic resumes instantly → TurnDetector ends the answer
///   → POST /v1/interview/turn → AI speaks the reply → ...
class InterviewController extends Notifier<InterviewUiState> {
  late AppSettings _settings;
  late ApiClient _api;
  late SessionRepository _repo;
  late KeyHeaders _keys;
  late TtsProvider _tts;
  MicStream? _mic;
  AnswerRecorder? _rec;
  StreamSubscription<TtsEvent>? _ttsSub;
  Timer? _clock;
  final Stopwatch _sw = Stopwatch();

  Map<String, dynamic> _engineState = {};
  // Whisper prompt for the next answer (topic key terms + fillers), from the backend; used
  // only by on-phone Whisper (Groq gets it on the server).
  String? _sttPrompt;
  String? _sessionId;
  String _docsDir = '';
  int _turnIdx = 0;
  String _kind = 'main';
  String? _questionType;
  Future<void> Function()? _retry;
  int? _latencyFrom;
  String? _latencyTurnId;
  bool _repeatRequested = false;
  // The last real question (not the "Take your time…" reprompt), so Repeat replays it.
  ({String text, String kind, String? type})? _asked;
  // Server voice (Gemini week 4, free Indian voice 2026-12-03): streamed with each reply.
  // Gemini fails -> the Indian voice; that fails too -> the phone voice.
  VoicePlayer? _voice;
  StreamSubscription<TtsEvent>? _voiceSub;
  String? _switchedVoice; // set for the rest of the interview after a fallback ('' = phone)
  bool _lastAudioIsAsked = false; // the player's saved audio is the current question
  bool _ending = false;
  Future<RecordedAnswer>? _inFlight; // the answer being recorded right now

  @override
  InterviewUiState build() {
    ref.onDispose(_cleanup);
    return const InterviewUiState();
  }

  bool get _alive => ref.mounted && !_ending;

  // ---------------------------------------------------------------- start
  Future<void> start({
    required String role,
    required String level,
    required int lengthMin,
    String mode = 'general',
  }) async {
    if (state.phase != InterviewPhase.idle && state.phase != InterviewPhase.error) return;
    state = state.copyWith(phase: InterviewPhase.starting, lengthMin: lengthMin, clearError: true,
        canRetry: false);

    _settings = await ref.read(settingsProvider.future);
    _api = await ref.read(apiClientProvider.future);
    _repo = await ref.read(sessionRepositoryProvider.future);
    _keys = ref.read(keyHeadersProvider);
    _tts = ref.read(ttsProvider);
    _docsDir = await ref.read(recordingsDirProvider)();

    if (await ref.read(micPermissionProvider)() != MicPermissionResult.granted) {
      _fail(ApiException('MIC_PERMISSION', 'SpeakRight needs the microphone to hear your answers.'),
          retry: () => start(role: role, level: level, lengthMin: lengthMin, mode: mode));
      return;
    }

    _mic = ref.read(micStreamFactoryProvider)();
    _rec = AnswerRecorder(_mic!);
    _ttsSub ??= _tts.events.listen(_onTtsEvent);
    _voice = ref.read(voicePlayerProvider);
    _voiceSub ??= _voice!.events.listen(_onTtsEvent);
    await ScreenAwake.set(true);

    final Map<String, dynamic> resp;
    try {
      final headers = await _keys.forCaps([
        Capability.liveLlm,
        Capability.liveLlmFallback,
        if (_wantGemini) Capability.tts,
      ], liveSpeed: _settings.interviewerSpeed);
      // No repeats across interviews: send what was asked in the last few sessions.
      final recent = await _repo.recentForRole(role);
      // Resume / JD / Real-interview modes: the pasted texts (read from the phone).
      final docs = ref.read(documentStoreProvider);
      final cv = mode == 'resume' || mode == 'mix' ? await docs.read(UserDoc.cv) ?? '' : '';
      final jd = mode == 'jd' || mode == 'mix' ? await docs.read(UserDoc.jd) ?? '' : '';
      // Open the mic while the first question is being written: saves ~0.2 s.
      final results = await Future.wait<dynamic>([
        _api.startInterview(role: role, level: level, lengthMin: lengthMin, headers: headers,
            liveSpeed: _settings.interviewerSpeed,
            recentTopics: recent.topics,
            recentQuestions: recent.questions,
            mode: mode,
            cvText: cv,
            jdText: jd,
            ttsVoice: _voiceNow,
            ttsFallback: _fallbackVoice,
            persona: _settings.interviewer),
        _mic!.open(),
      ]);
      resp = results[0] as Map<String, dynamic>;
    } on ApiException catch (e) {
      await _mic?.close();
      _mic = null;
      _fail(e, retry: () => start(role: role, level: level, lengthMin: lengthMin, mode: mode));
      return;
    }

    _engineState = Map<String, dynamic>.from(resp['state'] as Map);
    _sttPrompt = resp['stt_prompt'] as String?;
    _sessionId = await _repo.createSession(
        role: role, level: level, lengthMin: lengthMin, engineState: _engineState);
    await ref.read(settingsProvider.notifier).save(
        _settings.copyWith(lastRole: role, lastLevel: level, lastLengthMin: lengthMin, lastMode: mode));
    _sw.start();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (ref.mounted) state = state.copyWith(elapsedMs: _sw.elapsedMilliseconds);
    });
    state = state.copyWith(sessionId: _sessionId);
    _noteBackup(resp['llm']);
    _addLine(true, resp['message'] as String);
    await _speakThenListen(resp['message'] as String, 'main', resp['question_type'] as String?,
        voice: resp['_voice'] as VoiceStream?);
  }

  /// The server voice to ask for now ('' = the phone speaks).
  String get _voiceNow => _switchedVoice ?? _settings.serverVoice;

  /// Only Gemini needs the Gemini key (each request gets only the keys it needs).
  bool get _wantGemini => _voiceNow.isNotEmpty && !isIndianVoice(_voiceNow);

  /// With Gemini, the free Indian voice of the interviewer's gender is the backup.
  String get _fallbackVoice => _wantGemini
      ? indianVoiceFor((interviewerById(_settings.interviewer) ?? interviewers.first).gender)
      : '';

  /// Speaks [message]: the streamed server voice when it came with the reply, else (or if
  /// no audio arrived) the phone's own voice. Completes when speech has finished.
  Future<void> _say(String message, VoiceStream? voice, {bool asked = false}) async {
    if (voice != null && _voice != null) {
      final played = await _voice!.play(voice.pcm, sampleRate: voice.sampleRate);
      final switched = await voice.fallback;
      final err = await voice.error;
      if (switched != null && switched.isNotEmpty && _switchedVoice != switched) {
        // Gemini failed (e.g. the free tier's 10 a day): stay on the Indian voice instead
        // of waiting on Gemini every turn.
        _switchedVoice = switched;
        if (ref.mounted) {
          state = state.copyWith(backupNote: err == null && played > 0
              ? "The Gemini voice isn't available, so the free Indian voice is speaking for the rest of this interview."
              : null);
        }
      }
      if (played > 0) {
        _lastAudioIsAsked = asked;
        return;
      }
      if (err != null) {
        final wasGemini = _wantGemini;
        _switchedVoice = ''; // phone voice for the rest of the interview
        if (ref.mounted) {
          state = state.copyWith(backupNote: wasGemini && err.contains('RATE_LIMITED')
              ? "Gemini voice limit reached, so the phone's voice is speaking for the rest of this interview."
              : "The server voice isn't available right now, so the phone's voice is speaking.");
        }
      }
    }
    if (asked) _lastAudioIsAsked = false;
    await _tts.speak(message, voice: _settings.voice, rate: _settings.ttsRate);
  }

  // ---------------------------------------------------------------- loop
  Future<void> _speakThenListen(String message, String kind, String? questionType,
      {VoiceStream? voice, bool replay = false}) async {
    if (!_alive) return;
    _kind = kind;
    _questionType = questionType;
    if (kind != 'reprompt') _asked = (text: message, kind: kind, type: questionType);
    // The "Take your time" prompt is spoken but the QUESTION stays on screen (owner report).
    final reprompt = kind == 'reprompt' && _asked != null;
    state = state.copyWith(
        phase: InterviewPhase.interviewerSpeaking,
        currentQuestion: reprompt ? _asked!.text : message,
        coachNote: reprompt ? message : null,
        clearCoachNote: !reprompt,
        nearMax: false);
    // mic open, frames dropped while speaking. Repeat replays the saved Gemini audio
    // (no new, paid/rate-limited call) when it is this question's.
    if (!(replay && _lastAudioIsAsked && await (_voice?.replayLast() ?? Future.value(false)))) {
      await _say(message, voice, asked: kind != 'reprompt');
    }
    if (!_alive) return;
    await _listen();
  }

  void _onTtsEvent(TtsEvent e) {
    // Turn latency (TRD §5): end of the user's answer → interviewer starts speaking.
    if (e.type != TtsEventType.started || _latencyFrom == null) return;
    final ms = _sw.elapsedMilliseconds - _latencyFrom!;
    _latencyFrom = null;
    final id = _latencyTurnId;
    if (id != null) unawaited(_repo.setTurnLatency(id, ms));
    if (ref.mounted) state = state.copyWith(lastLatencyMs: ms);
  }

  Future<void> _listen() async {
    final turnId = _repo.newId();
    final rel = p.join('recordings', _sessionId!, '$turnId.wav');
    final path = p.join(_docsDir, rel);
    state = state.copyWith(phase: InterviewPhase.listening, prob: 0,
        turnState: TurnState.waitingForSpeech, onHold: false);
    unawaited(listeningHaptic(enabled: _settings.haptic));
    var frames = 0;
    final rec = await (_inFlight = _rec!.listen(
      wavPath: path,
      config: TurnDetectorConfig(silenceMs: _settings.silenceMs),
      onFrame: (ts, prob, db, elapsed) {
        if (++frames % 3 == 0 && ref.mounted) state = state.copyWith(prob: prob, turnState: ts);
      },
      onEvent: (e) {
        if (e.type == TurnEventType.nearMaxLength && ref.mounted) {
          state = state.copyWith(nearMax: true);
        }
      },
    ));
    _inFlight = null;
    if (rec.cancelled) {
      if (_repeatRequested && _alive) {
        _repeatRequested = false;
        final q = _asked; // the question itself, never the reprompt message
        await _speakThenListen(q?.text ?? state.currentQuestion, q?.kind ?? _kind,
            q?.type ?? _questionType, replay: true);
      }
      return;
    }
    if (!_alive) return;
    _latencyFrom = _sw.elapsedMilliseconds; // the answer just ended
    await _sendTurn(rec, turnId, rel);
  }

  Future<void> _sendTurn(RecordedAnswer rec, String turnId, String relPath) async {
    if (!_alive) return;
    state = state.copyWith(phase: InterviewPhase.thinking, clearError: true, canRetry: false);
    _engineState['elapsed_s'] = _sw.elapsedMilliseconds / 1000;
    final noAnswer = rec.reason == TurnEndReason.noAnswer || !rec.heardSpeech;

    // On-phone Whisper (if switched on): no Groq key and no audio upload for this turn.
    final phone = noAnswer
        ? null
        : await phoneTranscriptFor(ref, _settings, rec.path, _sttPrompt ?? fillerPrompt);
    if (!_alive) return;

    final Map<String, dynamic> resp;
    try {
      final headers = await _keys.forCaps([
        if (!noAnswer && phone == null) Capability.stt,
        Capability.liveLlm,
        Capability.liveLlmFallback,
        if (_wantGemini) Capability.tts,
      ], liveSpeed: _settings.interviewerSpeed);
      resp = await _api.turn(state: _engineState, headers: headers,
          wavPath: noAnswer ? null : rec.path, noAnswer: noAnswer,
          liveSpeed: _settings.interviewerSpeed, speechRegions: rec.speechRegions,
          ttsVoice: _voiceNow, ttsFallback: _fallbackVoice, phoneTranscript: phone);
    } on ApiException catch (e) {
      _latencyFrom = null;
      // Keep the recording: Retry resends the SAME audio (PRD US-3.6 AC2).
      _fail(e, retry: () async {
        _latencyFrom = _sw.elapsedMilliseconds;
        await _sendTurn(rec, turnId, relPath);
      });
      return;
    }
    if (!_alive) return;

    final transcript = Map<String, dynamic>.from(resp['transcript'] as Map);
    final text = (transcript['text'] as String? ?? '').trim();
    if (text.isNotEmpty) _addLine(false, text);
    if (noAnswer) await AnswerRecorder.deleteIfExists(rec.path);
    await _repo.saveTurn(
      id: turnId,
      sessionId: _sessionId!,
      idx: _turnIdx++,
      kind: _kind,
      questionText: state.currentQuestion,
      questionType: _questionType,
      audioPath: noAnswer ? null : relPath,
      durationMs: rec.durationMs,
      transcriptText: text,
      words: transcript['words'] as List?,
      segments: transcript['segments'] as List?,
      timings: (resp['timings_ms'] as Map?)?.cast<String, dynamic>(),
    );
    _latencyTurnId = turnId;
    if (!noAnswer && text.isNotEmpty) {
      // Pitch/volume analysis in the background while the next question is asked.
      ref.read(analysisQueueProvider).add(
          sessionId: _sessionId!, turnId: turnId, wavPath: rec.path, transcript: transcript);
    }
    _engineState = Map<String, dynamic>.from(resp['state'] as Map);
    _sttPrompt = resp['stt_prompt'] as String?;
    await _repo.updateSession(_sessionId!, engineState: _engineState);
    if (text.isNotEmpty) state = state.copyWith(answers: state.answers + 1);
    _noteBackup(resp['llm']);

    final message = resp['message'] as String;
    _addLine(true, message);
    if (resp['ended'] == true) {
      state = state.copyWith(phase: InterviewPhase.interviewerSpeaking, currentQuestion: message);
      await _say(message, resp['_voice'] as VoiceStream?);
      await _finish(completed: true);
      return;
    }
    final action = resp['action'] as String?;
    final kind = switch (action) { 'follow_up' => 'follow_up', 'reprompt' => 'reprompt', _ => 'main' };
    await _speakThenListen(message, kind, resp['question_type'] as String?,
        voice: resp['_voice'] as VoiceStream?);
  }

  // ---------------------------------------------------------------- user actions
  void done() => _rec?.done();

  /// Press and hold to think (owner request): while held, silence won't end the answer.
  void setHold(bool on) {
    if (state.phase != InterviewPhase.listening || _rec == null || state.onHold == on) return;
    _rec!.setHold(on);
    state = state.copyWith(onHold: on);
  }

  /// Hear the question again. Allowed until you've really started answering (about 1 s of
  /// speech). Before, any noise blocked it while the button still looked tappable.
  bool get canRepeat => state.phase == InterviewPhase.listening &&
      state.turnState != TurnState.armed && !(_rec?.isArmed ?? true);

  void repeat() {
    if (!canRepeat) return;
    _repeatRequested = true;
    _rec?.cancel();
  }

  Future<void> retry() async {
    final r = _retry;
    _retry = null;
    if (r == null) return;
    state = state.copyWith(clearError: true, canRetry: false);
    await r();
  }

  Future<void> endInterview() async {
    if (state.phase == InterviewPhase.ended) return;
    _ending = true;
    _rec?.cancel();
    // Let the cancelled take close and delete its WAV before we close the mic.
    await _inFlight?.timeout(const Duration(seconds: 2), onTimeout: () => throw TimeoutException(''))
        .then((_) {}, onError: (_) {});
    await _tts.stop();
    await _finish(completed: state.answers > 0);
  }

  // ---------------------------------------------------------------- helpers
  void _addLine(bool fromAi, String text) {
    if (ref.mounted) state = state.copyWith(lines: [...state.lines, ChatLine(fromAi, text)]);
  }

  void _noteBackup(Object? llm) {
    if (llm is! Map || !ref.mounted) return;
    if (llm['used_fallback'] == true) {
      state = state.copyWith(backupNote: backupNoteText(
          primary: _settings.interviewerSpeed == 'deep_gemini' ? 'Gemini' : 'Groq',
          warning: '${llm['warning'] ?? ''}'));
    } else {
      state = state.copyWith(clearBackupNote: true);
    }
  }

  void _fail(ApiException e, {required Future<void> Function() retry}) {
    _retry = retry;
    if (ref.mounted) {
      state = state.copyWith(phase: InterviewPhase.error, error: e, canRetry: true);
    }
  }

  Future<void> _finish({required bool completed}) async {
    _clock?.cancel();
    _sw.stop();
    await _mic?.close();
    _mic = null;
    await ScreenAwake.set(false);
    final id = _sessionId;
    if (id != null) {
      await _repo.updateSession(id, status: completed ? 'completed' : 'unfinished', ended: true,
          engineState: _engineState);
    }
    if (ref.mounted) state = state.copyWith(phase: InterviewPhase.ended);
  }

  void _cleanup() {
    _clock?.cancel();
    _ttsSub?.cancel();
    _voiceSub?.cancel();
    unawaited(_voice?.stop());
    final wasRunning = _mic != null;
    _rec?.cancel();
    unawaited(_mic?.close());
    if (wasRunning) {
      unawaited(ScreenAwake.set(false));
      final id = _sessionId;
      if (id != null && !_ending) unawaited(_repo.updateSession(id, status: 'unfinished'));
    }
  }
}
