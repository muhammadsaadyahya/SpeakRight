import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/api/api_client.dart';
import '../core/api/key_headers.dart';
import '../core/db/local_db.dart';
import '../core/db/session_repository.dart';
import '../core/settings/app_settings.dart';
import '../core/storage/document_store.dart';
import '../core/storage/key_store.dart';
import '../core/storage/recording_cleaner.dart';
import '../features/interview/mic/mic_stream.dart';
import '../providers/tts/flutter_tts_provider.dart';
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

/// Deletes old answer recordings (PRD F7 AC4/AC5); overridden in tests.
final recordingCleanerProvider = FutureProvider<RecordingCleaner>((ref) async => RecordingCleaner(
      await ref.watch(databaseProvider.future),
      (await getApplicationDocumentsDirectory()).path,
    ));
