import 'dart:async';

import 'package:vad/vad.dart';

import '../../../core/audio/mic_config.dart';

/// One 32 ms audio frame with Silero's speech probability.
typedef MicFrame = ({double isSpeech, List<double> frame});

/// The microphone as the interview sees it (TRD §4.2, week-1 design):
/// open ONCE per session, pause while TTS speaks (frames dropped), resume
/// the instant TTS finishes, close at the end. An interface so tests can
/// use a fake mic.
abstract class MicStream {
  Stream<MicFrame> get frames;
  Stream<String> get errors;
  Future<void> open();
  Future<void> resume();
  Future<void> pause();
  Future<void> close();
}

/// Real mic: Silero VAD v5 (bundled model) on the voiceRecognition source.
class VadMicStream implements MicStream {
  VadMicStream({bool noiseSuppress = true, bool echoCancel = true})
      : _config = buildRecordConfig(
          source: MicSource.voiceRecognition, // locked for v1 (week-1 spike)
          noiseSuppress: noiseSuppress,
          echoCancel: echoCancel,
        );

  static const _assetPath = 'assets/vad/';
  static const _model = 'v5';

  final RecordConfig _config;
  VadHandler? _vad;
  final _frames = StreamController<MicFrame>.broadcast();
  final _errors = StreamController<String>.broadcast();
  final List<StreamSubscription> _subs = [];

  @override
  Stream<MicFrame> get frames => _frames.stream;

  @override
  Stream<String> get errors => _errors.stream;

  Future<void> _startOrResume() => _vad!.startListening(
        model: _model,
        baseAssetPath: _assetPath,
        recordConfig: _config,
      );

  @override
  Future<void> open() async {
    if (_vad != null) return;
    _vad = VadHandler.create(isDebug: false);
    _subs.add(_vad!.onFrameProcessed.listen(
        (f) => _frames.add((isSpeech: f.isSpeech, frame: f.frame))));
    _subs.add(_vad!.onError.listen(_errors.add));
    await _startOrResume(); // opens the mic for the whole session
    await _vad!.pauseListening(); // ...but drops frames until we resume
  }

  @override
  Future<void> resume() => _startOrResume(); // paused → instant (~0-1 ms)

  @override
  Future<void> pause() async => _vad?.pauseListening();

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _vad?.stopListening(); // releases the microphone
    await _vad?.dispose();
    _vad = null;
  }
}
