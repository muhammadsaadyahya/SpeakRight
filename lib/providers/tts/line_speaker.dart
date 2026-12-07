import '../../core/api/api_client.dart';
import '../../core/api/voice_stream.dart';
import '../../core/settings/app_settings.dart';
import 'pcm_voice_player.dart';
import 'tts_provider.dart';

/// Fetches one line in a server voice. [fallback] = the Indian voice to use if Gemini fails.
typedef ServerVoiceFetch = Future<VoiceStream?> Function(String text, String voice, String fallback);

/// Speaks one line outside an interview (Retry, Learn, Technical prep) in the voice the
/// user picked: a server voice (Gemini, or the free Indian one) or the phone's voice.
///
/// Same rules as the interview:
/// - Gemini fails (no billing, the free tier's 10 a day, network) -> the server says the
///   line in the free Indian voice instead, and that voice is used for the rest of this
///   screen, so the user never waits on a broken Gemini twice.
/// - No server voice can speak -> the phone voice says it, for the rest of the screen.
///
/// Why a separate request (/v1/interview/say) and not inside the answer check like the
/// interview: here the question is known before anything is sent, so there is nothing to
/// combine it with. Trade-off: about 0.5-1 s before the first word, versus instantly with
/// the phone voice.
class LineSpeaker {
  LineSpeaker({
    required TtsProvider tts,
    required VoicePlayer player,
    this.phoneVoice,
    this.rate = 1.0,
    String serverVoice = '',
    this.fallbackVoice = '',
    ServerVoiceFetch? fetch,
  })  : _tts = tts,
        _player = player,
        _voice = fetch == null ? '' : serverVoice,
        _fetch = fetch;

  final TtsProvider _tts;
  final VoicePlayer _player;
  final TtsVoice? phoneVoice;
  final double rate;

  /// The Indian voice that replaces Gemini when it fails ('' = straight to the phone voice).
  final String fallbackVoice;
  final ServerVoiceFetch? _fetch;
  String _voice; // the server voice in use now; '' = phone voice
  bool _stopped = false;

  /// Set when another voice had to take over (shown on screen).
  String? note;

  /// The server voice in use now ('' = phone voice).
  String get currentVoice => _voice;

  /// Completes when the line has been spoken (the mic may then open).
  Future<void> speak(String text) async {
    final fetch = _fetch;
    if (fetch != null && _voice.isNotEmpty) {
      final gemini = !isIndianVoice(_voice);
      String? err;
      try {
        final v = await fetch(text, _voice, gemini ? fallbackVoice : '');
        if (v != null) {
          final played = await _player.play(v.pcm, sampleRate: v.sampleRate);
          final switched = await v.fallback;
          if (switched != null && switched.isNotEmpty) {
            _voice = switched; // keep the Indian voice; don't retry Gemini on every line
            note = "The Gemini voice isn't available, so the free Indian voice is reading the questions.";
          }
          if (played > 0 || _stopped) return;
          err = await v.error;
        }
      } on ApiException catch (e) {
        err = e.code;
      }
      if (_stopped) return;
      final wasGemini = !isIndianVoice(_voice);
      _voice = '';
      note = wasGemini && err != null && err.contains('RATE_LIMITED')
          ? "Gemini voice limit reached, so the phone's voice is reading the questions."
          : "The server voice isn't available right now, so the phone's voice is reading the questions.";
    }
    if (_stopped) return;
    await _tts.speak(text, voice: phoneVoice, rate: rate);
  }

  /// Leaving the screen: stop whichever voice is talking.
  Future<void> stop() async {
    _stopped = true;
    await _player.stop();
    await _tts.stop();
  }
}
