import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/app/providers.dart';
import 'package:speakright/core/api/api_client.dart';
import 'package:speakright/core/api/key_headers.dart';
import 'package:speakright/core/db/local_db.dart';
import 'package:speakright/core/db/session_repository.dart';
import 'package:speakright/core/permissions/mic_permission.dart';
import 'package:speakright/core/settings/app_settings.dart';
import 'package:speakright/core/storage/key_store.dart';
import 'package:speakright/features/interview/interview_controller.dart';
import 'package:speakright/features/report/analysis_queue.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';

class FakeSettings extends SettingsController {
  @override
  Future<AppSettings> build() async =>
      const AppSettings(backendUrl: 'http://laptop:8000', silenceMs: 1000, privacyAccepted: true);
  @override
  Future<void> save(AppSettings s) async => state = AsyncData(s);
}

const engineState = {'role': 'backend', 'level': 'junior', 'length_min': 5, 'elapsed_s': 0,
  'difficulty': 2, 'topics_used': ['rest_design'], 'current_topic': 'rest_design',
  'prompt_version': 'interviewer_v1'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('backup banner names the provider that actually failed', () {
    expect(backupNoteText(primary: 'Gemini', warning: 'PROVIDER_UNAVAILABLE'),
        'Gemini was busy or slow, so the Thorough (Groq) interviewer answered this question.');
    expect(backupNoteText(primary: 'Groq', warning: 'LIVE_LLM_KEY_INVALID'),
        'Backup interviewer in use: Groq rejected your key. Fix it in Settings.');
  });
  sqfliteFfiInit();

  late Directory tmp;
  late Database db;
  late FakeMicStream mic;
  late FakeTts tts;
  late FakeBackend backend;
  late ProviderContainer container;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('iv');
    db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    mic = FakeMicStream();
    tts = FakeTts();
    backend = FakeBackend({
      '/v1/interview/start': (_) => (200, {
            'message': 'Hi, I am your interviewer today. What makes an API RESTful?',
            'question_type': 'technical', 'action': 'main', 'state': engineState, 'ended': false,
            'llm': {'provider': 'groq', 'used_fallback': false, 'warning': null},
          }),
      '/v1/interview/turn': (_) => (200, {
            'transcript': {'text': 'I would use nouns and HTTP verbs', 'words': [], 'segments': [],
              'duration_s': 1.5},
            'assessment': 'vague', 'action': 'follow_up', 'message': 'Which status code for a new user?',
            'question_type': 'technical', 'state': {...engineState, 'followups_on_current': 1},
            'ended': false,
            'llm': {'provider': 'gemini', 'used_fallback': true, 'warning': 'LIVE_LLM_RATE_LIMITED'},
            'timings_ms': {'stt': 300, 'llm': 600, 'total': 900},
          }),
    });
    container = ProviderContainer(overrides: [
      settingsProvider.overrideWith(FakeSettings.new),
      apiClientProvider.overrideWith(
          (ref) async => ApiClient('http://laptop:8000', dio: Dio()..httpClientAdapter = backend)),
      sessionRepositoryProvider.overrideWith((ref) async => SessionRepository(db)),
      keyHeadersProvider.overrideWithValue(
          KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_test', ProviderKey.llm: 'AIza_test'}))),
      ttsProvider.overrideWithValue(tts),
      micStreamFactoryProvider.overrideWithValue(() => mic),
      recordingsDirProvider.overrideWithValue(() async => tmp.path),
      micPermissionProvider.overrideWithValue(() async => MicPermissionResult.granted),
    ]);
  });

  tearDown(() async {
    await container.read(analysisQueueProvider).idle(); // uploads hold the WAV open (Windows)
    container.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('full loop: question → answer → upload → follow-up → end', () async {
    final sub = container.listen(interviewControllerProvider, (_, __) {});
    final ctl = container.read(interviewControllerProvider.notifier);
    final secondListen = Completer<void>();
    mic.onResume = () async {
      if (mic.resumes == 1) {
        await mic.emit(0.9, 1500); // answer
        await mic.emit(0.05, 1100); // pause > 1 s setting → end of turn
      } else if (!secondListen.isCompleted) {
        secondListen.complete();
      }
    };

    unawaited(ctl.start(role: 'backend', level: 'junior', lengthMin: 5));
    await secondListen.future.timeout(const Duration(seconds: 5));

    final s = container.read(interviewControllerProvider);
    expect(mic.opened, isTrue);
    // opening question → follow-up (no separate "Okay.": the reply opens with its own reaction)
    expect(tts.spoken, ['Hi, I am your interviewer today. What makes an API RESTful?',
      'Which status code for a new user?']);
    expect(s.phase, InterviewPhase.listening);
    expect(s.answers, 1);
    expect(s.backupNote, 'Groq hit its rate limit, so the backup interviewer answered this question.');
    expect(s.lines.map((l) => l.text), contains('I would use nouns and HTTP verbs'));

    // The turn request carried exactly the STT + live + fallback keys, never the report key.
    final turnReq = backend.requests.firstWhere((r) => r.path == '/v1/interview/turn');
    expect(turnReq.headers['X-STT-Key'], 'gsk_test');
    expect(turnReq.headers['X-Live-LLM-Key'], 'gsk_test');
    expect(turnReq.headers['X-Live-LLM-Fallback-Key'], 'AIza_test');
    expect(turnReq.headers.containsKey('X-Report-LLM-Key'), isFalse);
    final fields = Map.fromEntries((turnReq.data as FormData).fields);
    expect(fields['live_speed'], 'thorough'); // default setting
    expect(jsonDecode(fields['speech_regions']!), [
      [0, 1504]
    ]); // Silero regions in WAV ms, for word timing on the backend
    final startReq = backend.requests.firstWhere((r) => r.path == '/v1/interview/start');
    expect(startReq.headers.containsKey('X-STT-Key'), isFalse);
    expect((startReq.data as Map).containsKey('recent_questions'), isTrue);
    expect((startReq.data as Map)['persona'], 'ananya'); // the interviewer's personality
    expect((startReq.data as Map).containsKey('tts_voice'), isFalse); // phone voice

    // Saved on the phone: one turn with transcript, audio path and latency.
    final turns = await db.query('turns');
    expect(turns.single['transcript_text'], 'I would use nouns and HTTP verbs');
    expect(turns.single['question_text'], startsWith('Hi, I am your interviewer'));
    expect(turns.single['audio_path'], startsWith('recordings'));
    expect(turns.single['latency_ms'], isNotNull);

    await ctl.endInterview();
    expect(container.read(interviewControllerProvider).phase, InterviewPhase.ended);
    expect(mic.closed, isTrue);
    expect((await db.query('sessions')).single['status'], 'completed');
    sub.close();
  });

  test('network failure keeps the answer and Retry resends it', () async {
    var calls = 0;
    backend.routes['/v1/interview/turn'] = (o) {
      calls++;
      if (calls == 1) throw DioException.connectionError(requestOptions: o, reason: 'down');
      return (200, {
        'transcript': {'text': 'second try', 'words': [], 'segments': [], 'duration_s': 1},
        'assessment': 'ok', 'action': 'next_question', 'message': 'Next one?',
        'question_type': 'technical', 'state': engineState, 'ended': false,
        'llm': {'provider': 'groq', 'used_fallback': false, 'warning': null},
      });
    };
    final sub = container.listen(interviewControllerProvider, (_, __) {});
    final ctl = container.read(interviewControllerProvider.notifier);
    mic.onResume = () async {
      if (mic.resumes == 1) {
        await mic.emit(0.9, 1200);
        await mic.emit(0.05, 1100);
      }
    };
    unawaited(ctl.start(role: 'backend', level: 'junior', lengthMin: 5));
    for (var i = 0; i < 200 && container.read(interviewControllerProvider).phase != InterviewPhase.error; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final s = container.read(interviewControllerProvider);
    expect(s.phase, InterviewPhase.error);
    expect(s.error!.isNetwork, isTrue);
    expect(s.canRetry, isTrue);

    unawaited(ctl.retry());
    for (var i = 0; i < 200 && !tts.spoken.contains('Next one?'); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(tts.spoken.last, 'Next one?');
    expect(calls, 2);
    await ctl.endInterview();
    sub.close();
  });

  test('Repeat after the "take your time" prompt replays the question, not the prompt', () async {
    const reprompt = 'Take your time. Even a partial answer is fine; tell me what you know, '
        'or tap Repeat to hear the question again.';
    backend.routes['/v1/interview/turn'] = (_) => (200, {
          'transcript': {'text': '', 'words': [], 'segments': [], 'duration_s': 0},
          'action': 'reprompt', 'message': reprompt, 'question_type': 'technical',
          'state': engineState, 'ended': false,
          'llm': {'provider': 'groq', 'used_fallback': false, 'warning': null},
        });
    final sub = container.listen(interviewControllerProvider, (_, __) {});
    final ctl = container.read(interviewControllerProvider.notifier);
    mic.onResume = () async {
      if (mic.resumes == 1) await mic.emit(0.05, 20100); // 20 s of silence: no answer
    };
    unawaited(ctl.start(role: 'backend', level: 'junior', lengthMin: 5));
    for (var i = 0; i < 300 && !tts.spoken.contains(reprompt); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    for (var i = 0; i < 300 && container.read(interviewControllerProvider).phase != InterviewPhase.listening; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    // the question stays on screen; the prompt is a note under it (owner report)
    final shown = container.read(interviewControllerProvider);
    expect(shown.currentQuestion, 'Hi, I am your interviewer today. What makes an API RESTful?');
    expect(shown.coachNote, reprompt);
    ctl.repeat();
    for (var i = 0; i < 300 && tts.spoken.length < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(tts.spoken, [
      'Hi, I am your interviewer today. What makes an API RESTful?',
      reprompt,
      'Hi, I am your interviewer today. What makes an API RESTful?', // the question again
    ]);
    await ctl.endInterview();
    sub.close();
  });

  group('Gemini voice', () {
    String ndjson(Map<String, dynamic> body, {bool fail = false}) => [
          jsonEncode({...body, 'audio': {'format': 'pcm_s16le', 'sample_rate': 24000}}),
          if (!fail) jsonEncode({'pcm': base64Encode(List.filled(8, 1))}),
          jsonEncode(fail ? {'tts_error': {'code': 'TTS_RATE_LIMITED', 'message': 'x'}} : {'end': true}),
        ].join('\n');

    late FakeVoicePlayer voice;
    late ProviderContainer c;
    setUp(() {
      voice = FakeVoicePlayer();
      c = ProviderContainer(overrides: [
        settingsProvider.overrideWith(GeminiSettings.new),
        apiClientProvider.overrideWith(
            (ref) async => ApiClient('http://laptop:8000', dio: Dio()..httpClientAdapter = backend)),
        sessionRepositoryProvider.overrideWith((ref) async => SessionRepository(db)),
        keyHeadersProvider.overrideWithValue(
            KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_test', ProviderKey.llm: 'AIza_test'}))),
        ttsProvider.overrideWithValue(tts),
        voicePlayerProvider.overrideWithValue(voice),
        micStreamFactoryProvider.overrideWithValue(() => mic),
        recordingsDirProvider.overrideWithValue(() async => tmp.path),
        micPermissionProvider.overrideWithValue(() async => MicPermissionResult.granted),
      ]);
    });
    tearDown(() async {
      await c.read(analysisQueueProvider).idle();
      c.dispose();
    });

    const opening = {
      'message': 'Hi, I am your interviewer today. What makes an API RESTful?',
      'question_type': 'technical', 'action': 'main', 'state': engineState, 'ended': false,
      'llm': {'provider': 'groq', 'used_fallback': false, 'warning': null},
    };

    test('the streamed Gemini voice speaks instead of the phone, with the TTS key sent', () async {
      backend.routes['/v1/interview/start'] = (_) => (200, RawBody(ndjson(opening)));
      final sub = c.listen(interviewControllerProvider, (_, __) {});
      final listening = Completer<void>();
      mic.onResume = () { if (!listening.isCompleted) listening.complete(); };
      unawaited(c.read(interviewControllerProvider.notifier).start(role: 'backend', level: 'junior', lengthMin: 5));
      await listening.future.timeout(const Duration(seconds: 5));
      expect(voice.played, [8]);
      expect(tts.spoken, isEmpty); // the phone voice stayed quiet
      final req = backend.requests.firstWhere((r) => r.path == '/v1/interview/start');
      expect(req.headers['X-TTS-Key'], 'AIza_test');
      expect((req.data as Map)['tts_voice'], 'en-in-advisor-6');

      // Repeat replays the saved audio: no new Gemini call, no phone voice
      final starts = backend.requests.length;
      c.read(interviewControllerProvider.notifier).repeat();
      for (var i = 0; i < 100 && voice.replays == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(voice.replays, 1);
      expect(tts.spoken, isEmpty);
      expect(backend.requests.length, starts);
      await c.read(interviewControllerProvider.notifier).endInterview();
      sub.close();
    });

    test('Gemini fails: the free Indian voice says the line instead, and the app says why', () async {
      final body = [
        jsonEncode({...opening, 'audio': {'format': 'pcm_s16le', 'sample_rate': 24000}}),
        jsonEncode({'voice_fallback': {'code': 'TTS_RATE_LIMITED', 'voice': 'indic-female'}}),
        jsonEncode({'pcm': base64Encode(List.filled(8, 1))}),
        jsonEncode({'end': true}),
      ].join('\n');
      backend.routes['/v1/interview/start'] = (_) => (200, RawBody(body));
      final sub = c.listen(interviewControllerProvider, (_, __) {});
      final listening = Completer<void>();
      mic.onResume = () { if (!listening.isCompleted) listening.complete(); };
      unawaited(c.read(interviewControllerProvider.notifier).start(role: 'backend', level: 'junior', lengthMin: 5));
      await listening.future.timeout(const Duration(seconds: 5));
      final req = backend.requests.firstWhere((r) => r.path == '/v1/interview/start');
      expect((req.data as Map)['tts_fallback'], 'indic-female'); // the default interviewer is female
      expect(voice.played, [8]); // the Indian voice played
      expect(tts.spoken, isEmpty); // not the phone voice
      expect(c.read(interviewControllerProvider).backupNote, contains('free Indian voice'));
      await c.read(interviewControllerProvider.notifier).endInterview();
      sub.close();
    });

    test('a Gemini limit falls back to the phone voice and says why', () async {
      backend.routes['/v1/interview/start'] = (_) => (200, RawBody(ndjson(opening, fail: true)));
      final sub = c.listen(interviewControllerProvider, (_, __) {});
      final listening = Completer<void>();
      mic.onResume = () { if (!listening.isCompleted) listening.complete(); };
      unawaited(c.read(interviewControllerProvider.notifier).start(role: 'backend', level: 'junior', lengthMin: 5));
      await listening.future.timeout(const Duration(seconds: 5));
      expect(tts.spoken, [opening['message']]); // same line, phone voice
      expect(c.read(interviewControllerProvider).backupNote, contains('Gemini voice limit'));
      await c.read(interviewControllerProvider.notifier).endInterview();
      sub.close();
    });
  });
}

class GeminiSettings extends SettingsController {
  @override
  Future<AppSettings> build() async => const AppSettings(backendUrl: 'http://laptop:8000',
      silenceMs: 1000, privacyAccepted: true, serverVoice: 'en-in-advisor-6');
  @override
  Future<void> save(AppSettings s) async => state = AsyncData(s);
}
