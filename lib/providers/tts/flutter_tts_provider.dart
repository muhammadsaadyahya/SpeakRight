import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import 'tts_provider.dart';

/// Device text-to-speech via flutter_tts: free, instant and offline (TRD D5).
class FlutterTtsProvider implements TtsProvider {
  FlutterTtsProvider() {
    _tts.setStartHandler(() => _events.add(const TtsEvent(TtsEventType.started)));
    _tts.setCompletionHandler(
        () => _events.add(const TtsEvent(TtsEventType.completed)));
    _tts.setErrorHandler(
        (msg) => _events.add(TtsEvent(TtsEventType.error, message: '$msg')));
  }

  final FlutterTts _tts = FlutterTts();
  final _events = StreamController<TtsEvent>.broadcast();
  bool _configured = false;

  Future<void> _configure() async {
    if (_configured) return;
    // Makes speak() complete only when the utterance has finished.
    await _tts.awaitSpeakCompletion(true);
    await _tts.setLanguage('en-US');
    _configured = true;
  }

  @override
  Stream<TtsEvent> get events => _events.stream;

  @override
  Future<List<TtsVoice>> voices() async {
    final raw = await _tts.getVoices;
    final list = <TtsVoice>[];
    if (raw is List) {
      for (final v in raw) {
        if (v is Map) {
          final name = '${v['name'] ?? ''}';
          final locale = '${v['locale'] ?? ''}';
          if (locale.toLowerCase().startsWith('en')) {
            list.add(TtsVoice(name: name, locale: locale));
          }
        }
      }
    }
    list.sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  @override
  Future<void> speak(String text, {TtsVoice? voice, double rate = 1.0}) async {
    await _configure();
    if (voice != null) await _tts.setVoice(voice.toMap());
    // flutter_tts on Android: 0.5 is the normal speaking rate.
    await _tts.setSpeechRate(0.5 * rate);
    await _tts.speak(text);
  }

  @override
  Future<void> stop() => _tts.stop();

  @override
  Future<void> dispose() async {
    await _tts.stop();
    await _events.close();
  }
}
