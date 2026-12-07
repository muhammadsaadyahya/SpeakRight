import 'package:sqflite/sqflite.dart';

import '../../features/interview/turn_detector.dart';
import '../../providers/tts/tts_provider.dart';

/// Device-local, non-secret settings (TRD §9 `settings` table). Never keys.
class AppSettings {
  const AppSettings({
    this.backendUrl = defaultBackendUrl,
    this.silenceMs = defaultSilenceMs,
    this.haptic = true,
    this.ttsRate = 1.0,
    this.privacyAccepted = false,
    this.lastRole = 'backend',
    this.lastLevel = 'junior',
    this.lastLengthMin = 15,
    this.interviewerSpeed = 'thorough',
    this.lastMode = 'general',
    this.ttsVoice = '',
    this.ttsVoiceLocale = '',
    this.serverVoice = '',
    this.interviewer = 'ananya',
    this.autoDeleteDays = 7,
    this.sttOnDevice = false,
  });

  /// Set at build time: flutter run --dart-define=BACKEND_URL=http://192.168.1.7:8000
  static const defaultBackendUrl = String.fromEnvironment('BACKEND_URL');

  final String backendUrl;
  final int silenceMs;
  final bool haptic;
  final double ttsRate;
  final bool privacyAccepted;
  final String lastRole;
  final String lastLevel;
  final int lastLengthMin;

  /// "Interviewer": thorough (default; won 5-3 in the owner's blind A/B test), fast,
  /// deep (gpt-oss-120b thinking hard) or deep_gemini (Gemini 3.8 Flash, thinking high).
  /// The backend maps each to model IDs in its config.
  final String interviewerSpeed;
  static const interviewerSpeeds = ['thorough', 'fast', 'deep', 'deep_gemini'];

  /// Question mode: general bank / resume deep dive / JD-specific / real-interview mix.
  final String lastMode;
  static const modes = ['general', 'resume', 'jd', 'mix'];

  /// Interviewer voice picked in Settings (PRD F7 AC2); empty = the phone's default voice.
  final String ttsVoice;
  final String ttsVoiceLocale;

  /// The voice made on our server and streamed to the phone: a Gemini library voice id
  /// (premium, e.g. en-in-advisor-6, needs the Gemini key) or a free Indian voice
  /// ("indic-female" / "indic-male", owner 2026-12-03, no key). Empty = the phone speaks.
  /// Stored under the older key 'gemini_voice', so existing settings keep working.
  final String serverVoice;
  bool get usesServerVoice => serverVoice.isNotEmpty;
  bool get usesIndianVoice => isIndianVoice(serverVoice);
  bool get usesGemini => usesServerVoice && !usesIndianVoice;

  /// The interviewer's personality (voice_catalog.dart): changes how questions are asked.
  final String interviewer;

  /// Delete answer recordings older than this many days; 0 = never (PRD F7 AC4).
  final int autoDeleteDays;
  static const autoDeleteOptions = [1, 3, 7, 30, 0];

  /// Transcribe answers ON the phone (Whisper tiny.en) instead of with Groq (owner
  /// 2026-12-03). Off by default: Groq is far more accurate. See core/stt/device_stt.dart.
  final bool sttOnDevice;

  TtsVoice? get voice =>
      ttsVoice.isEmpty ? null : TtsVoice(name: ttsVoice, locale: ttsVoiceLocale);

  AppSettings copyWith({
    String? backendUrl,
    int? silenceMs,
    bool? haptic,
    double? ttsRate,
    bool? privacyAccepted,
    String? lastRole,
    String? lastLevel,
    int? lastLengthMin,
    String? interviewerSpeed,
    String? lastMode,
    String? ttsVoice,
    String? ttsVoiceLocale,
    String? serverVoice,
    String? interviewer,
    int? autoDeleteDays,
    bool? sttOnDevice,
  }) =>
      AppSettings(
        backendUrl: backendUrl ?? this.backendUrl,
        silenceMs: silenceMs ?? this.silenceMs,
        haptic: haptic ?? this.haptic,
        ttsRate: ttsRate ?? this.ttsRate,
        privacyAccepted: privacyAccepted ?? this.privacyAccepted,
        lastRole: lastRole ?? this.lastRole,
        lastLevel: lastLevel ?? this.lastLevel,
        lastLengthMin: lastLengthMin ?? this.lastLengthMin,
        interviewerSpeed: interviewerSpeed ?? this.interviewerSpeed,
        lastMode: lastMode ?? this.lastMode,
        ttsVoice: ttsVoice ?? this.ttsVoice,
        ttsVoiceLocale: ttsVoiceLocale ?? this.ttsVoiceLocale,
        serverVoice: serverVoice ?? this.serverVoice,
        interviewer: interviewer ?? this.interviewer,
        autoDeleteDays: autoDeleteDays ?? this.autoDeleteDays,
        sttOnDevice: sttOnDevice ?? this.sttOnDevice,
      );

  Map<String, String> toRows() => {
        'backend_url': backendUrl,
        'silence_ms': '$silenceMs',
        'haptic': haptic ? '1' : '0',
        'tts_rate': '$ttsRate',
        'privacy_accepted': privacyAccepted ? '1' : '0',
        'last_role': lastRole,
        'last_level': lastLevel,
        'last_length_min': '$lastLengthMin',
        'interviewer_speed': interviewerSpeed,
        'last_mode': lastMode,
        'tts_voice': ttsVoice,
        'tts_voice_locale': ttsVoiceLocale,
        'gemini_voice': serverVoice,
        'interviewer': interviewer,
        'auto_delete_days': '$autoDeleteDays',
        'stt_on_device': sttOnDevice ? '1' : '0',
      };

  static AppSettings fromRows(Map<String, String> r) {
    const d = AppSettings();
    final silence = int.tryParse(r['silence_ms'] ?? '') ?? d.silenceMs;
    return AppSettings(
      backendUrl: r['backend_url'] ?? d.backendUrl,
      silenceMs: silence.clamp(minSilenceMs, maxSilenceMs),
      haptic: (r['haptic'] ?? '1') == '1',
      privacyAccepted: r['privacy_accepted'] == '1',
      lastRole: r['last_role'] ?? d.lastRole,
      lastLevel: r['last_level'] ?? d.lastLevel,
      lastLengthMin: int.tryParse(r['last_length_min'] ?? '') ?? d.lastLengthMin,
      interviewerSpeed: interviewerSpeeds.contains(r['interviewer_speed'])
          ? r['interviewer_speed']!
          : d.interviewerSpeed,
      lastMode: modes.contains(r['last_mode']) ? r['last_mode']! : d.lastMode,
      ttsVoice: r['tts_voice'] ?? '',
      ttsVoiceLocale: r['tts_voice_locale'] ?? '',
      serverVoice: r['gemini_voice'] ?? '',
      interviewer: r['interviewer'] ?? d.interviewer,
      autoDeleteDays: autoDeleteOptions.contains(int.tryParse(r['auto_delete_days'] ?? ''))
          ? int.parse(r['auto_delete_days']!)
          : d.autoDeleteDays,
      ttsRate: (double.tryParse(r['tts_rate'] ?? '') ?? d.ttsRate).clamp(0.8, 1.2),
      sttOnDevice: r['stt_on_device'] == '1',
    );
  }
}

class SettingsRepository {
  SettingsRepository(this._db);
  final Database _db;

  Future<AppSettings> load() async {
    final rows = await _db.query('settings');
    return AppSettings.fromRows({
      for (final r in rows) r['key'] as String: r['value'] as String,
    });
  }

  Future<void> save(AppSettings s) async {
    final batch = _db.batch();
    s.toRows().forEach((k, v) => batch.insert('settings', {'key': k, 'value': v},
        conflictAlgorithm: ConflictAlgorithm.replace));
    await batch.commit(noResult: true);
  }
}

/// The free Indian voices run on our server (backend app/providers/indic_tts.py).
bool isIndianVoice(String voice) => voice.startsWith('indic-');

/// The Indian voice for an interviewer of this gender (also Gemini's automatic backup).
String indianVoiceFor(String gender) =>
    gender.toLowerCase().startsWith('m') ? 'indic-male' : 'indic-female';
