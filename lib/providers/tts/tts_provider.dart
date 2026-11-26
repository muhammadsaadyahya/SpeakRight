/// Text-to-speech interface (TRD §3.2). v1: device TTS (FlutterTtsProvider).
/// Later: a premium "natural voice" (Gemini TTS) behind the same interface.
library;

class TtsVoice {
  const TtsVoice({required this.name, required this.locale});
  final String name;
  final String locale;

  Map<String, String> toMap() => {'name': name, 'locale': locale};

  @override
  String toString() => '$name ($locale)';
}

enum TtsEventType { started, completed, error }

class TtsEvent {
  const TtsEvent(this.type, {this.message});
  final TtsEventType type;
  final String? message;
}

abstract class TtsProvider {
  /// English voices available on this device.
  Future<List<TtsVoice>> voices();

  /// Speaks [text] and completes when speech has FINISHED, so the caller can
  /// switch the microphone on only after the interviewer stops talking.
  Future<void> speak(String text, {TtsVoice? voice, double rate = 1.0});

  Future<void> stop();

  /// `started` gives the exact moment used to measure turn latency.
  Stream<TtsEvent> get events;

  Future<void> dispose();
}
