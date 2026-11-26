import 'package:sqflite/sqflite.dart';

import '../../features/interview/turn_detector.dart';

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
      };

  static AppSettings fromRows(Map<String, String> r) {
    const d = AppSettings();
    final silence = int.tryParse(r['silence_ms'] ?? '') ?? d.silenceMs;
    return AppSettings(
      backendUrl: r['backend_url'] ?? d.backendUrl,
      silenceMs: silence.clamp(minSilenceMs, maxSilenceMs),
      haptic: (r['haptic'] ?? '1') == '1',
      ttsRate: double.tryParse(r['tts_rate'] ?? '') ?? d.ttsRate,
      privacyAccepted: r['privacy_accepted'] == '1',
      lastRole: r['last_role'] ?? d.lastRole,
      lastLevel: r['last_level'] ?? d.lastLevel,
      lastLengthMin: int.tryParse(r['last_length_min'] ?? '') ?? d.lastLengthMin,
      interviewerSpeed: interviewerSpeeds.contains(r['interviewer_speed'])
          ? r['interviewer_speed']!
          : d.interviewerSpeed,
      lastMode: modes.contains(r['last_mode']) ? r['last_mode']! : d.lastMode,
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
