import 'dart:async';
import 'dart:io';

import '../../../core/audio/audio_math.dart';
import '../../../core/audio/wav_writer.dart';
import '../turn_detector.dart';
import 'mic_stream.dart';

class RecordedAnswer {
  RecordedAnswer({
    required this.path,
    required this.durationMs,
    required this.reason,
    required this.heardSpeech,
    required this.cancelled,
    this.firstFrameDelayMs,
    this.speechRegions = const [],
  });

  final String path;
  final int durationMs;
  final TurnEndReason reason;
  final bool heardSpeech;
  final bool cancelled; // e.g. the user tapped Repeat: discard this take
  final int? firstFrameDelayMs; // resume → first frame (week-1: ~70 ms)
  final List<List<int>> speechRegions; // Silero [startMs, endMs] in WAV time
}

/// Records ONE answer: resume the open mic, write every frame to a WAV,
/// let the TurnDetector decide when the answer is over, then pause the mic.
class AnswerRecorder {
  AnswerRecorder(this._mic);
  final MicStream _mic;

  TurnDetector? _det;
  Completer<void>? _done;
  bool _cancelled = false;

  bool get isListening => _det?.isListening ?? false;
  bool get heardSpeech => (_det?.speechMs ?? 0) > 0;

  /// The user has really started answering (~1 s of speech; the end-of-turn timer runs).
  bool get isArmed => _det?.state == TurnState.armed;

  /// "Need time": pause automatic end-of-answer (Done still works).
  void setHold(bool on) => _det?.setHold(on);
  bool get onHold => _det?.onHold ?? false;

  Future<RecordedAnswer> listen({
    required String wavPath,
    required TurnDetectorConfig config,
    void Function(TurnState state, double prob, double db, int elapsedMs)? onFrame,
    void Function(TurnEvent event)? onEvent,
  }) async {
    // Set up BEFORE the first await, so a cancel() that arrives while the file is
    // still opening is remembered (bug found in week 2: End interview at that exact
    // moment was ignored and the recording kept the WAV file open).
    _cancelled = false;
    _done = Completer<void>();
    final wav = await WavWriter.open(wavPath);
    if (_cancelled) {
      final f = await wav.close();
      if (await f.exists()) await f.delete();
      return RecordedAnswer(path: f.path, durationMs: 0, reason: TurnEndReason.done,
          heardSpeech: false, cancelled: true);
    }
    final det = TurnDetector(config)..start();
    _det = det;
    final clock = Stopwatch()..start();
    int? firstFrameMs;

    final sub = _mic.frames.listen((f) {
      if (!det.isListening) return;
      firstFrameMs ??= clock.elapsedMilliseconds;
      wav.addSamples(f.frame);
      final frameMs = (f.frame.length * 1000 / WavWriter.sampleRate).round();
      final evs = det.onFrame(f.isSpeech, frameMs: frameMs);
      evs.forEach(onEvent ?? (_) {});
      onFrame?.call(det.state, f.isSpeech, rmsDbfs(f.frame), det.elapsedMs);
      if (det.state == TurnState.ended) _finish();
    });

    await _mic.resume();
    await _done!.future;
    await _mic.pause(); // frames dropped again (e.g. while TTS speaks)
    await sub.cancel();
    final file = await wav.close();

    final result = RecordedAnswer(
      path: file.path,
      durationMs: wav.duration.inMilliseconds,
      reason: det.endReason ?? TurnEndReason.done,
      heardSpeech: det.speechMs > 0,
      cancelled: _cancelled,
      firstFrameDelayMs: firstFrameMs,
      speechRegions: det.speechRegions,
    );
    if (_cancelled && await file.exists()) await file.delete();
    _det = null;
    return result;
  }

  /// The user tapped Done.
  void done() {
    final det = _det;
    if (det == null || !det.isListening) return;
    det.done().forEach((_) {});
    _finish();
  }

  /// Abandon this take (Repeat, End interview). The file is deleted.
  void cancel() {
    _cancelled = true;
    done();
    _finish();
  }

  void _finish() {
    if (!(_done?.isCompleted ?? true)) _done!.complete();
  }

  static Future<void> deleteIfExists(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}
