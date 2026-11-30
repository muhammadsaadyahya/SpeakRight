import '../storage/key_store.dart';

/// The jobs the backend can do with a user's key (TRD §6: one header PAIR each).
enum Capability {
  stt('X-STT', 'groq', ProviderKey.stt),
  liveLlm('X-Live-LLM', 'groq', ProviderKey.stt),
  liveLlmFallback('X-Live-LLM-Fallback', 'gemini', ProviderKey.llm),
  reportLlm('X-Report-LLM', 'gemini', ProviderKey.llm),
  reportLlmFallback('X-Report-LLM-Fallback', 'groq', ProviderKey.stt), // week 3: Groq backup
  tts('X-TTS', 'gemini', ProviderKey.llm); // week 4: premium Gemini voice

  const Capability(this.headerPrefix, this.provider, this.key);

  final String headerPrefix;

  /// v1 provider for this job. Later this becomes a user setting per capability.
  final String provider;

  /// Which saved key powers it. v1: Groq key → STT + live; Gemini key → fallback + report.
  final ProviderKey key;
}

/// Builds the header pairs for exactly the capabilities an endpoint needs,
/// so each request carries only the keys it uses.
class KeyHeaders {
  KeyHeaders(this._store);
  final KeyStore _store;

  /// [liveSpeed] = the "Interviewer" setting. For "deep_gemini" the live interviewer
  /// runs on the Gemini key and its backup on the Groq key (a different provider, so an
  /// overloaded Gemini doesn't take the backup down with it).
  Future<Map<String, String>> forCaps(Iterable<Capability> caps,
      {String liveSpeed = 'thorough'}) async {
    final out = <String, String>{};
    for (final c in caps) {
      var provider = c.provider;
      var keyName = c.key;
      if (liveSpeed == 'deep_gemini' && c == Capability.liveLlm) {
        provider = 'gemini';
        keyName = ProviderKey.llm;
      } else if (liveSpeed == 'deep_gemini' && c == Capability.liveLlmFallback) {
        provider = 'groq';
        keyName = ProviderKey.stt;
      }
      final key = await _store.read(keyName);
      if (key == null || key.isEmpty) continue; // backend answers <CAP>_KEY_MISSING
      out['${c.headerPrefix}-Provider'] = provider;
      out['${c.headerPrefix}-Key'] = key;
    }
    return out;
  }

  /// Headers from keys typed in the setup screen, before they're saved.
  static Map<String, String> fromRaw({String? groq, String? gemini}) {
    final out = <String, String>{};
    void put(Capability c, String? key) {
      if (key == null || key.trim().isEmpty) return;
      out['${c.headerPrefix}-Provider'] = c.provider;
      out['${c.headerPrefix}-Key'] = key.trim();
    }

    put(Capability.stt, groq); // checks the Groq key
    put(Capability.reportLlm, gemini); // checks the Gemini key
    return out;
  }
}
