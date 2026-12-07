import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/api/api_client.dart';
import '../core/api/key_headers.dart';
import '../core/api/voice_stream.dart';
import '../core/db/local_db.dart';
import '../core/db/session_repository.dart';
import '../core/settings/app_settings.dart';
import '../core/stt/device_stt.dart';
import '../core/storage/document_store.dart';
import '../core/storage/key_store.dart';
import '../core/storage/recording_cleaner.dart';
import '../features/interview/mic/mic_stream.dart';
import '../features/settings/voice_catalog.dart';
import '../providers/tts/flutter_tts_provider.dart';
import '../providers/tts/line_speaker.dart';
import '../providers/tts/pcm_voice_player.dart';
import '../providers/tts/tts_provider.dart';

/// App-wide dependencies. Every one can be overridden in tests with a fake.

final keyStoreProvider = Provider<KeyStore>((ref) => KeyStore());

/// The pasted CV and job description, as private text files.
final documentStoreProvider = Provider<DocumentStore>(
    (ref) => DocumentStore(() async => (await getApplicationDocumentsDirectory()).path));

final keyHeadersProvider = Provider<KeyHeaders>((ref) => KeyHeaders(ref.watch(keyStoreProvider)));

final ttsProvider = Provider<TtsProvider>((ref) {
  final tts = FlutterTtsProvider();
  ref.onDispose(tts.dispose);
  return tts;
});

final databaseProvider = FutureProvider<Database>((ref) => LocalDb.open());

final sessionRepositoryProvider = FutureProvider<SessionRepository>(
    (ref) async => SessionRepository(await ref.watch(databaseProvider.future)));

/// A NEW mic per interview session (opened once, closed at the end).
final micStreamFactoryProvider = Provider<MicStream Function()>((ref) => () => VadMicStream());

class SettingsController extends AsyncNotifier<AppSettings> {
  late SettingsRepository _repo;

  @override
  Future<AppSettings> build() async {
    _repo = SettingsRepository(await ref.watch(databaseProvider.future));
    return _repo.load();
  }

  Future<void> save(AppSettings s) async {
    await _repo.save(s);
    state = AsyncData(s);
  }
}

final settingsProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Rebuilt whenever the backend URL setting changes.
final apiClientProvider = FutureProvider<ApiClient>((ref) async {
  final s = await ref.watch(settingsProvider.future);
  return ApiClient(s.backendUrl);
});

/// Past interviews (History tab, Home "last interview"). Invalidated when a report is saved.
final historyProvider = FutureProvider.autoDispose<List<SessionSummary>>(
    (ref) async => (await ref.watch(sessionRepositoryProvider.future)).history());

/// Plays the streamed Gemini interviewer voice (premium); overridden in tests.
final voicePlayerProvider = Provider<VoicePlayer>((ref) => PcmVoicePlayer());

/// Reads a question aloud outside an interview (Retry, Learn, Technical prep) in the voice
/// picked in Settings: Gemini (needs the Gemini key; the free Indian voice is its backup),
/// the free Indian voice (no key), or the phone voice.
/// Everything is read up front, so it still works if [ref]'s owner is closing.
LineSpeaker lineSpeakerFor(Ref ref, AppSettings s) {
  final keys = ref.read(keyHeadersProvider);
  final api = ref.read(apiClientProvider.future);
  final gender = (interviewerById(s.interviewer) ?? interviewers.first).gender;
  return LineSpeaker(
    tts: ref.read(ttsProvider),
    player: ref.read(voicePlayerProvider),
    phoneVoice: s.voice,
    rate: s.ttsRate,
    serverVoice: s.serverVoice,
    fallbackVoice: indianVoiceFor(gender),
    fetch: !s.usesServerVoice
        ? null
        : (text, voice, fallback) async {
            // only Gemini needs the key; each request gets only the keys it needs
            final headers = isIndianVoice(voice) ? <String, String>{} : await keys.forCaps([Capability.tts]);
            final resp = await (await api).say(voice: voice, text: text, headers: headers, fallback: fallback);
            return resp['_voice'] as VoiceStream?;
          },
  );
}

/// On-phone Whisper (optional, Settings → Transcription); overridden in tests.
final deviceSttProvider = Provider<DeviceStt>((ref) {
  final stt = DeviceStt();
  ref.onDispose(stt.release);
  return stt;
});

/// The answer's transcript made ON the phone when that mode is on, else null (the backend
/// then transcribes the uploaded audio with Groq). Any problem (model missing, Whisper
/// error) also returns null, so the answer still gets through via Groq.
Future<Map<String, dynamic>?> phoneTranscriptFor(
    Ref ref, AppSettings s, String wavPath, String prompt) async {
  if (!s.sttOnDevice) return null;
  final stt = ref.read(deviceSttProvider);
  try {
    if (!await stt.isDownloaded()) return null;
    final t = await stt.transcribe(wavPath, prompt: prompt);
    return (t['text'] as String).trim().isEmpty ? null : t; // nothing heard: let Groq try
  } catch (_) {
    return null;
  }
}

/// Deletes old answer recordings (PRD F7 AC4/AC5); overridden in tests.
final recordingCleanerProvider = FutureProvider<RecordingCleaner>((ref) async => RecordingCleaner(
      await ref.watch(databaseProvider.future),
      (await getApplicationDocumentsDirectory()).path,
    ));
