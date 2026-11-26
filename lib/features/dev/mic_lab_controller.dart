import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:vad/vad.dart';

import '../../app/providers.dart';
import '../../core/audio/audio_math.dart';
import '../../core/audio/mic_config.dart';
import '../../core/audio/wav_writer.dart';
import '../../core/permissions/mic_permission.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/listening_indicator.dart';
import 'mic_lab_tests.dart';

/// Where the Silero model is bundled (pubspec assets). Never a CDN.
const vadAssetPath = 'assets/vad/';
const vadModel = 'v5';

class MicLabState {
  const MicLabState({
    this.test = MicTest.gainNormal,
    this.source = MicSource.voiceRecognition,
    this.noiseSuppress = true,
    this.echoCancel = true,
    this.silenceMs = defaultSilenceMs,
    this.ttsDelayMs = 0,
    this.haptic = true,
    this.sessionMinutes = 15,
    this.running = false,
    this.status = 'Ready',
    this.permissionBlocked = false,
    this.turnState = TurnState.idle,
    this.micPhase = MicPhase.idle,
    this.sessionTurn = 0,
    this.prob = 0,
    this.db = -120,
    this.elapsedMs = 0,
    this.log = const [],
    this.files = const [],
  });

  final MicTest test;
  final MicSource source;
  final bool noiseSuppress;
  final bool echoCancel;
  final int silenceMs;
  final int ttsDelayMs;
  final bool haptic;
  final int sessionMinutes;
  final bool running;
  final String status;
  final bool permissionBlocked;
  final TurnState turnState;
  final MicPhase micPhase;
  final int sessionTurn;
  final double prob;
  final double db;
  final int elapsedMs;
  final List<String> log;
  final List<String> files;

  MicLabState copyWith({
    MicTest? test,
    MicSource? source,
    bool? noiseSuppress,
    bool? echoCancel,
    int? silenceMs,
    int? ttsDelayMs,
    bool? haptic,
    int? sessionMinutes,
    bool? running,
    String? status,
    bool? permissionBlocked,
    TurnState? turnState,
    MicPhase? micPhase,
    int? sessionTurn,
    double? prob,
    double? db,
    int? elapsedMs,
    List<String>? log,
    List<String>? files,
  }) =>
      MicLabState(
        test: test ?? this.test,
        source: source ?? this.source,
        noiseSuppress: noiseSuppress ?? this.noiseSuppress,
        echoCancel: echoCancel ?? this.echoCancel,
        silenceMs: silenceMs ?? this.silenceMs,
        ttsDelayMs: ttsDelayMs ?? this.ttsDelayMs,
        haptic: haptic ?? this.haptic,
        sessionMinutes: sessionMinutes ?? this.sessionMinutes,
        running: running ?? this.running,
        status: status ?? this.status,
        permissionBlocked: permissionBlocked ?? this.permissionBlocked,
        turnState: turnState ?? this.turnState,
        micPhase: micPhase ?? this.micPhase,
        sessionTurn: sessionTurn ?? this.sessionTurn,
        prob: prob ?? this.prob,
        db: db ?? this.db,
        elapsedMs: elapsedMs ?? this.elapsedMs,
        log: log ?? this.log,
        files: files ?? this.files,
      );
}

final micLabProvider =
    NotifierProvider.autoDispose<MicLabController, MicLabState>(
        MicLabController.new);

/// Drives spike takes.
///
/// Single take: (optional TTS) → start mic → listen → stop mic.
/// Session:     open mic ONCE → for each question: pause frames, TTS speaks,
///              resume frames the moment TTS completes, listen → close mic at end.
///              vad's pauseListening keeps the recorder running but drops the
///              frames, so nothing the phone says reaches the VAD or the WAV.
class MicLabController extends Notifier<MicLabState> {
  VadHandler? _vad;
  final List<StreamSubscription> _subs = [];
  WavWriter? _wav;
  TurnDetector? _det;
  final List<double> _probs = [];
  final List<Map<String, Object?>> _events = [];
  final Stopwatch _sw = Stopwatch();
  int? _startListeningMs;
  int? _firstFrameMs;
  int? _ttsEndedAtMs;
  String? _basePath;
  int _frames = 0;
  bool _finishing = false;
  bool _listening = false; // true only while frames belong to the user's answer
  MicLabState? _takeConfig;

  // session mode
  bool _session = false;
  bool _sessionStop = false;
  Completer<void>? _turnDone;
  Completer<void> _stopSignal = Completer<void>();

  @override
  MicLabState build() {
    ref.onDispose(_disposeAll);
    Future.microtask(refreshFiles);
    return const MicLabState();
  }

  // ---- settings (ignored while running) ----
  void setTest(MicTest t) => _set(() => state.copyWith(test: t));
  void setSource(MicSource s) => _set(() => state.copyWith(source: s));
  void setNoiseSuppress(bool v) => _set(() => state.copyWith(noiseSuppress: v));
  void setEchoCancel(bool v) => _set(() => state.copyWith(echoCancel: v));
  void setSilenceMs(int v) => _set(() => state.copyWith(silenceMs: v));
  void setTtsDelayMs(int v) => _set(() => state.copyWith(ttsDelayMs: v));
  void setHaptic(bool v) => _set(() => state.copyWith(haptic: v));
  void setSessionMinutes(int v) => _set(() => state.copyWith(sessionMinutes: v));

  void _set(MicLabState Function() f) {
    if (!state.running) state = f();
  }

  void _logLine(String line) {
    final t = _sw.isRunning ? '${_sw.elapsedMilliseconds}ms ' : '';
    final log = [...state.log, '$t$line'];
    state = state.copyWith(log: log.length > 200 ? log.sublist(log.length - 200) : log);
  }

  Future<Directory> _labDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'mic_lab'));
  }

  Future<void> refreshFiles() async {
    final dir = await _labDir();
    if (!await dir.exists()) {
      state = state.copyWith(files: const []);
      return;
    }
    final names = <String>[];
    await for (final e in dir.list()) {
      if (e is Directory) {
        final n = await e.list().where((f) => f.path.endsWith('.wav')).length;
        names.add('${p.basename(e.path)}/ ($n turns)');
      } else if (e.path.endsWith('.wav')) {
        names.add(p.basename(e.path));
      }
    }
    names.sort((a, b) => b.compareTo(a));
    state = state.copyWith(files: names);
  }

  Future<void> deleteAllRecordings() async {
    if (state.running) return;
    final dir = await _labDir();
    if (await dir.exists()) await dir.delete(recursive: true);
    await refreshFiles();
    state = state.copyWith(status: 'Deleted all lab recordings');
  }

  Future<void> openSettings() => openMicSettings();

  String _timestamp() => DateTime.now()
      .toIso8601String()
      .replaceAll(RegExp(r'[:\-]'), '')
      .replaceAll('T', '_')
      .split('.')
      .first;

  Future<bool> _permissionOk() async {
    final perm = await ensureMicPermission();
    if (perm == MicPermissionResult.granted) return true;
    state = state.copyWith(
      status: perm == MicPermissionResult.permanentlyDenied
          ? 'Microphone blocked. Open Settings → Permissions → Microphone.'
          : 'Microphone permission denied. Tap Start to ask again.',
      permissionBlocked: perm == MicPermissionResult.permanentlyDenied,
    );
    return false;
  }

  /// Starts the mic, or (if paused) resumes frames instantly. Same parameters
  /// every time, so vad keeps the loaded model.
  Future<void> _startOrResume(MicLabState cfg) => _vad!.startListening(
        model: vadModel,
        baseAssetPath: vadAssetPath,
        recordConfig: buildRecordConfig(
          source: cfg.source,
          noiseSuppress: cfg.noiseSuppress,
          echoCancel: cfg.echoCancel,
        ),
      );

  void _resetTurn(String basePath, int silenceMs, {int? maxAnswerMs}) {
    _basePath = basePath;
    _det = TurnDetector(TurnDetectorConfig(
      silenceMs: silenceMs,
      maxAnswerMs: maxAnswerMs ?? 180000,
    ));
    _probs.clear();
    _events.clear();
    _frames = 0;
    _startListeningMs = null;
    _firstFrameMs = null;
    _ttsEndedAtMs = null;
  }

  // ---- single take ----
  Future<void> startTake() async {
    if (state.running) return;
    if (state.test == MicTest.session) return _runSession();
    if (!await _permissionOk()) return;

    final cfg = state;
    _takeConfig = cfg;
    _session = false;
    _finishing = false;
    final name =
        '${_timestamp()}_${cfg.test.name}_${cfg.source.name}_ns${cfg.noiseSuppress ? 1 : 0}_ec${cfg.echoCancel ? 1 : 0}';
    _resetTurn(p.join((await _labDir()).path, name), cfg.silenceMs,
        maxAnswerMs: cfg.test == MicTest.echoTail ? 3000 : null);
    _wav = await WavWriter.open('$_basePath.wav');
    state = state.copyWith(
      running: true,
      permissionBlocked: false,
      log: const [],
      status: 'Preparing…',
      turnState: TurnState.idle,
      micPhase: MicPhase.idle,
      prob: 0,
      db: -120,
      elapsedMs: 0,
    );
    _sw
      ..reset()
      ..start();

    try {
      if (cfg.test == MicTest.echoTail) {
        state = state.copyWith(
            status: 'Interviewer speaking… stay silent',
            micPhase: MicPhase.interviewerSpeaking);
        await ref.read(ttsProvider).speak(echoTailTtsText);
        _ttsEndedAtMs = _sw.elapsedMilliseconds;
        _logLine('TTS finished');
        if (cfg.ttsDelayMs > 0) {
          await Future<void>.delayed(Duration(milliseconds: cfg.ttsDelayMs));
        }
      }
      _ensureVad();
      _det!.start();
      _listening = true;
      final before = _sw.elapsedMilliseconds;
      await _startOrResume(cfg);
      _startListeningMs = _sw.elapsedMilliseconds - before;
      _logLine('startListening took ${_startListeningMs}ms');
      state = state.copyWith(
          status: 'Listening…',
          turnState: TurnState.waitingForSpeech,
          micPhase: MicPhase.listening);
      unawaited(listeningHaptic(enabled: cfg.haptic));
    } catch (e) {
      _logLine('ERROR starting: $e');
      await _finish(error: '$e');
    }
  }

  // ---- session: mic always open ----
  Future<void> _runSession() async {
    if (!await _permissionOk()) return;
    final cfg = state;
    _takeConfig = cfg;
    _session = true;
    _sessionStop = false;
    _stopSignal = Completer<void>();
    final sessionDir = p.join((await _labDir()).path,
        'session_${_timestamp()}_${cfg.source.name}_sil${cfg.silenceMs}');
    await Directory(sessionDir).create(recursive: true);
    final tts = ref.read(ttsProvider);
    final turns = <Map<String, Object?>>[];
    String? error;

    state = state.copyWith(
      running: true,
      permissionBlocked: false,
      log: const [],
      status: 'Opening mic…',
      micPhase: MicPhase.idle,
      sessionTurn: 0,
      turnState: TurnState.idle,
    );
    _sw
      ..reset()
      ..start();

    try {
      _ensureVad();
      final t0 = _sw.elapsedMilliseconds;
      _listening = false; // frames arriving now are not an answer
      await _startOrResume(cfg); // opens the mic ONCE for the whole session
      await _vad!.pauseListening(); // drop frames until the first question is spoken
      _logLine('mic opened in ${_sw.elapsedMilliseconds - t0}ms; stays open');

      final limitMs = cfg.sessionMinutes * 60 * 1000;
      for (var i = 0; !_sessionStop && _sw.elapsedMilliseconds < limitMs; i++) {
        final q = sessionQuestions[i % sessionQuestions.length];
        state = state.copyWith(
          sessionTurn: i + 1,
          status: 'Q${i + 1}: $q',
          micPhase: MicPhase.interviewerSpeaking,
          turnState: TurnState.idle,
        );
        final ttsStart = _sw.elapsedMilliseconds;
        // mic open, frames paused. "End session" can interrupt the wait.
        await Future.any([tts.speak(q), _stopSignal.future]);
        final ttsEnd = _sw.elapsedMilliseconds;
        if (_sessionStop) break;

        _resetTurn(p.join(sessionDir, 'turn${(i + 1).toString().padLeft(2, '0')}'),
            cfg.silenceMs);
        _ttsEndedAtMs = ttsEnd;
        _wav = await WavWriter.open('$_basePath.wav');
        _turnDone = Completer<void>();
        _det!.start();
        _listening = true;
        final r0 = _sw.elapsedMilliseconds;
        await _startOrResume(cfg); // paused → resumes instantly
        _startListeningMs = _sw.elapsedMilliseconds - r0;
        state = state.copyWith(
            micPhase: MicPhase.listening, turnState: TurnState.waitingForSpeech);
        unawaited(listeningHaptic(enabled: cfg.haptic));

        await _turnDone!.future;
        _listening = false;
        await _vad!.pauseListening();
        state = state.copyWith(micPhase: MicPhase.thinking);

        final wav = _wav!;
        _wav = null;
        await wav.close();
        final side = _sidecar(wav, null)
          ..addAll({
            'session_turn': i + 1,
            'question': q,
            'tts_ms': ttsEnd - ttsStart,
            'tts_end_to_first_frame_ms':
                _firstFrameMs == null ? null : _firstFrameMs! - ttsEnd,
            'session_elapsed_ms': _sw.elapsedMilliseconds,
          });
        await File('$_basePath.json')
            .writeAsString(const JsonEncoder.withIndent(' ').convert(side));
        turns.add({
          'turn': i + 1,
          'end_reason': _det?.endReason?.name,
          'duration_ms': wav.duration.inMilliseconds,
          'tts_end_to_first_frame_ms': side['tts_end_to_first_frame_ms'],
          'resume_ms': _startListeningMs,
        });
        _logLine('turn ${i + 1}: ${_det?.endReason?.name}, '
            'first frame ${side['tts_end_to_first_frame_ms']}ms after TTS');
      }
    } catch (e) {
      error = '$e';
      _logLine('ERROR in session: $e');
    } finally {
      _listening = false;
      try {
        await _vad?.stopListening(); // release the mic at the end of the session
      } catch (_) {}
      final w = _wav;
      _wav = null;
      await w?.close();
      _sw.stop();
      await File(p.join(sessionDir, 'session_summary.json')).writeAsString(
        const JsonEncoder.withIndent(' ').convert({
          'app': 'speakright_mic_lab_session',
          'created_at': DateTime.now().toIso8601String(),
          'source': cfg.source.name,
          'noise_suppress': cfg.noiseSuppress,
          'echo_cancel': cfg.echoCancel,
          'silence_ms': cfg.silenceMs,
          'haptic': cfg.haptic,
          'planned_minutes': cfg.sessionMinutes,
          'elapsed_ms': _sw.elapsedMilliseconds,
          'stopped_by_user': _sessionStop,
          'error': error,
          'turns': turns,
        }),
      );
      _session = false;
      state = state.copyWith(
        running: false,
        micPhase: MicPhase.idle,
        turnState: TurnState.idle,
        status: error != null
            ? 'Session stopped with error after ${turns.length} turns'
            : 'Session finished: ${turns.length} turns in '
                '${(_sw.elapsedMilliseconds / 60000).toStringAsFixed(1)} min',
      );
      await refreshFiles();
    }
  }

  /// Stop the session after the current step (or immediately if listening).
  Future<void> endSession() async {
    if (!_session) return;
    _sessionStop = true;
    if (!_stopSignal.isCompleted) _stopSignal.complete();
    if (_listening) {
      done();
    } else {
      await ref.read(ttsProvider).stop();
    }
  }

  void _ensureVad() {
    if (_vad != null) return;
    _vad = VadHandler.create(isDebug: false);
    _subs.add(_vad!.onFrameProcessed.listen(_onFrame));
    _subs.add(_vad!.onError.listen((msg) {
      _logLine('VAD error: $msg');
      if (state.running && !_session) _finish(error: msg);
    }));
  }

  void _onFrame(({double isSpeech, double notSpeech, List<double> frame}) f) {
    final det = _det;
    // Frames outside the user's answer (e.g. while TTS speaks) are discarded.
    if (!_listening || !state.running || det == null || !det.isListening) return;
    _firstFrameMs ??= _sw.elapsedMilliseconds;
    _wav?.addSamples(f.frame);
    _probs.add(f.isSpeech);
    final frameMs = (f.frame.length * 1000 / WavWriter.sampleRate).round();
    final evs = det.onFrame(f.isSpeech, frameMs: frameMs);
    for (final e in evs) {
      _events.add({'type': e.type.name, 'at_ms': e.atMs, 'reason': e.reason?.name});
      _logLine('turn: $e');
    }
    _frames++;
    if (evs.isNotEmpty || _frames % 3 == 0) {
      state = state.copyWith(
        prob: f.isSpeech,
        db: rmsDbfs(f.frame),
        turnState: det.state,
        elapsedMs: det.elapsedMs,
      );
    }
    if (det.state == TurnState.ended) _turnEnded();
  }

  void _turnEnded() {
    if (_session) {
      if (!(_turnDone?.isCompleted ?? true)) _turnDone!.complete();
    } else {
      _finish();
    }
  }

  void done() {
    final det = _det;
    if (!state.running || det == null || !det.isListening) return;
    for (final e in det.done()) {
      _events.add({'type': e.type.name, 'at_ms': e.atMs, 'reason': e.reason?.name});
      _logLine('turn: $e');
    }
    _turnEnded();
  }

  Future<void> _finish({String? error}) async {
    if (_finishing) return;
    _finishing = true;
    _listening = false;
    try {
      await _vad?.stopListening(); // single take: release the mic
    } catch (e) {
      _logLine('stopListening error: $e');
    }
    final wav = _wav;
    _wav = null;
    String saved = '';
    if (wav != null) {
      final file = await wav.close();
      saved = p.basename(file.path);
      await File('$_basePath.json').writeAsString(
        const JsonEncoder.withIndent(' ').convert(_sidecar(wav, error)),
      );
    }
    _sw.stop();
    state = state.copyWith(
      running: false,
      micPhase: MicPhase.idle,
      turnState: _det?.state ?? TurnState.idle,
      status: error != null
          ? 'Stopped with error (saved $saved)'
          : 'Saved $saved (${_det?.endReason?.name ?? '-'})',
    );
    await refreshFiles();
  }

  Map<String, Object?> _sidecar(WavWriter wav, String? error) {
    final cfg = _takeConfig ?? state;
    return {
      'app': 'speakright_mic_lab',
      'format_version': 2,
      'created_at': DateTime.now().toIso8601String(),
      'test': cfg.test.name,
      'source': cfg.source.name,
      'noise_suppress': cfg.noiseSuppress,
      'echo_cancel': cfg.echoCancel,
      'auto_gain': false,
      'audio_interruption': 'none',
      'mic_always_open': _session,
      'sample_rate': WavWriter.sampleRate,
      'vad_model': vadModel,
      'frame_ms': 32,
      'silence_ms': cfg.silenceMs,
      'tts_text': cfg.test == MicTest.echoTail ? echoTailTtsText : null,
      'tts_delay_ms': cfg.test == MicTest.echoTail ? cfg.ttsDelayMs : null,
      'tts_ended_at_ms': _ttsEndedAtMs,
      'reference_text': cfg.test.referenceText,
      'start_listening_ms': _startListeningMs,
      'first_frame_ms': _firstFrameMs,
      'end_reason': _det?.endReason?.name,
      'duration_ms': wav.duration.inMilliseconds,
      'error': error,
      'events': _events,
      'probs': [for (final x in _probs) double.parse(x.toStringAsFixed(3))],
    };
  }

  Future<void> _disposeAll() async {
    _sessionStop = true;
    for (final s in _subs) {
      await s.cancel();
    }
    await _vad?.dispose();
    await _wav?.close();
  }
}
