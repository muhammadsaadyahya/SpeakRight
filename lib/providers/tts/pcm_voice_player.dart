import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';

import 'tts_provider.dart';

/// Plays the streamed Gemini voice (raw 16-bit PCM) as chunks arrive, so the first
/// words play ~0.8 s after the reply is ready instead of after the whole sentence.
/// Keeps the last audio so Repeat replays it without another (paid / rate-limited)
/// Gemini call.
abstract class VoicePlayer {
  /// Completes when everything has been PLAYED (the mic may then reopen). Returns the
  /// number of bytes played (0 = nothing arrived, so the caller can fall back).
  Future<int> play(Stream<Uint8List> pcm, {required int sampleRate});

  /// Replays the last fully played audio, if any. Returns false when there is none.
  Future<bool> replayLast();

  Future<void> stop();

  /// `started` when the first sound plays (used for the turn-latency number).
  Stream<TtsEvent> get events;
}

class PcmVoicePlayer implements VoicePlayer {
  final _events = StreamController<TtsEvent>.broadcast();
  Uint8List? _last;
  int _lastRate = 24000;
  int? _setupRate;
  Completer<void>? _drained;
  bool _streamDone = false;
  bool _stopped = false;

  @override
  Stream<TtsEvent> get events => _events.stream;

  Future<void> _setup(int rate) async {
    if (_setupRate == rate) return;
    await FlutterPcmSound.setup(sampleRate: rate, channelCount: 1);
    await FlutterPcmSound.setFeedThreshold(rate ~/ 20); // callback when < 50 ms is queued
    _setupRate = rate;
    FlutterPcmSound.setFeedCallback((remaining) {
      if (remaining == 0 && _streamDone && !(_drained?.isCompleted ?? true)) _drained!.complete();
    });
  }

  @override
  Future<int> play(Stream<Uint8List> pcm, {required int sampleRate}) async {
    await _setup(sampleRate);
    _stopped = false;
    _streamDone = false;
    _drained = Completer<void>();
    final all = BytesBuilder(copy: false);
    var carry = <int>[]; // an odd byte left over between chunks (16-bit samples)
    var started = false;
    await for (final chunk in pcm) {
      if (_stopped) break;
      var bytes = chunk;
      if (carry.isNotEmpty) bytes = Uint8List.fromList([...carry, ...chunk]);
      final even = bytes.length - bytes.length % 2;
      carry = bytes.sublist(even);
      if (even == 0) continue;
      final data = Uint8List.sublistView(bytes, 0, even);
      all.add(data);
      await FlutterPcmSound.feed(PcmArrayInt16(bytes: ByteData.sublistView(data)));
      if (!started) {
        started = true;
        _events.add(const TtsEvent(TtsEventType.started));
      }
    }
    final n = all.length;
    if (n == 0 || _stopped) return n;
    _streamDone = true;
    // A short silence guarantees one more "buffer empty" callback after the last chunk.
    await FlutterPcmSound.feed(PcmArrayInt16.zeros(count: sampleRate ~/ 50));
    await _drained!.future.timeout(Duration(milliseconds: n * 1000 ~/ (sampleRate * 2) + 3000),
        onTimeout: () {});
    _last = all.takeBytes();
    _lastRate = sampleRate;
    _events.add(const TtsEvent(TtsEventType.completed));
    return n;
  }

  @override
  Future<bool> replayLast() async {
    final last = _last;
    if (last == null) return false;
    _last = null; // play() stores it again
    await play(Stream.value(last), sampleRate: _lastRate);
    return true;
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    if (!(_drained?.isCompleted ?? true)) _drained!.complete();
    if (_setupRate == null) return; // never played: nothing to release
    await FlutterPcmSound.release();
    _setupRate = null;
  }
}
