import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import 'voice_stream.dart';

/// Error from the backend in its standard format (TRD §6.4), or a network failure.
class ApiException implements Exception {
  ApiException(this.code, this.message, {this.capability, this.status});

  final String code; // e.g. LIVE_LLM_RATE_LIMITED, NETWORK, TIMEOUT
  final String message;
  final String? capability;
  final int? status;

  bool get isNetwork => code == 'NETWORK' || code == 'TIMEOUT';
  bool get isKeyProblem => code.endsWith('_KEY_INVALID') || code.endsWith('_KEY_MISSING');

  @override
  String toString() => 'ApiException($code)'; // never includes headers/keys
}

class VerifyResult {
  VerifyResult(this.ok, this.code, this.message);
  final bool ok;
  final String? code;
  final String? message;
}

/// "Deep" interviewer modes can think for up to ~30 s, plus the backup: allow 75 s.
const interviewTimeout = Duration(seconds: 75);

/// The report can take a while (one AI pass + backup), and pitch analysis ~22 s per answer.
const reportTimeout = Duration(seconds: 150);

/// Timeouts for a request that uploads an answer of [bytes] (slow-internet fix, 2026-12-03).
///
/// dio's sendTimeout covers the WHOLE upload, so the old fixed 15 s failed for answers
/// longer than about a minute on slow mobile data (a WAV is ~32 KB per second of speech).
/// Now: 15 s + the time the file takes at 0.5 Mbps (below our 1-5 Mbps design range), so a
/// 3-minute answer (~5.8 MB) gets ~107 s.
///
/// The wait for the reply ([base] = what the endpoint needs after transcription) also grows,
/// because the server waits 15 s + 5 s per MB for Groq and retries once (backend config).
({Duration send, Duration receive}) uploadTimeouts(int bytes, Duration base) {
  const bytesPerSecond = 62500; // 0.5 Mbps
  final sendMs = 15000 + bytes * 1000 ~/ bytesPerSecond;
  final sttMs = 2 * (15000 + 5 * bytes ~/ 1000); // 2 tries x (15 s + 5 s per MB)
  return (send: Duration(milliseconds: sendMs), receive: base + Duration(milliseconds: sttMs));
}

/// Talks to the SpeakRight backend with dio (TRD O4).
/// No logging interceptor on purpose: request headers carry API keys.
class ApiClient {
  ApiClient(String baseUrl, {Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            )) {
    _dio.options.baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
  }

  final Dio _dio;

  Future<T> _call<T>(Future<Response<dynamic>> Function() send, T Function(dynamic) parse) async {
    try {
      final r = await send();
      return parse(r.data);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Like [_call], but when [voice] is set the reply is read as a stream: the reply map
  /// comes first and the Gemini voice follows under "_voice" (see voice_stream.dart).
  Future<Map<String, dynamic>> _callVoice(
      Future<Response<dynamic>> Function(Options extra) send, bool voice) async {
    if (!voice) {
      return _call(() => send(Options()), (d) => Map<String, dynamic>.from(d as Map));
    }
    try {
      final r = await send(Options(responseType: ResponseType.stream));
      return readMaybeVoice(r.data as ResponseBody);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is ResponseBody) {
        // error bodies arrive as a stream too: decode them to the usual JSON first
        try {
          final text = await utf8.decodeStream(data.stream.cast<List<int>>());
          e.response!.data = jsonDecode(text);
        } catch (_) {}
      }
      throw _toApiException(e);
    }
  }

  static ApiException _toApiException(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return ApiException('TIMEOUT', 'The server took too long to answer.');
    }
    final data = e.response?.data;
    final err = data is Map ? data['error'] : null;
    if (err is Map) {
      return ApiException('${err['code']}', '${err['message']}',
          capability: err['capability'] as String?, status: e.response?.statusCode);
    }
    if (e.response == null) {
      return ApiException('NETWORK', 'Could not reach the SpeakRight server.');
    }
    return ApiException('HTTP_${e.response?.statusCode}', 'Unexpected server error.',
        status: e.response?.statusCode);
  }

  /// [base] options plus timeouts sized for uploading the WAV at [wavPath].
  static Future<Options> _upload(String wavPath, Options base, Duration receiveBase) async {
    final t = uploadTimeouts(await File(wavPath).length(), receiveBase);
    return base.copyWith(sendTimeout: t.send, receiveTimeout: t.receive);
  }

  Future<String> health() => _call(() => _dio.get('/health'), (d) => '${d['version']}');

  /// Returns results keyed by capability name (stt, live_llm, ...).
  Future<Map<String, VerifyResult>> verifyKeys(Map<String, String> headers) => _call(
        () => _dio.post('/v1/keys/verify', options: Options(headers: headers)),
        (d) => {
          for (final e in (d as Map).entries)
            '${e.key}': VerifyResult(e.value['ok'] == true, e.value['code'] as String?,
                e.value['message'] as String?),
        },
      );

  Future<Map<String, dynamic>> startInterview({
    required String role,
    required String level,
    required int lengthMin,
    required Map<String, String> headers,
    String liveSpeed = 'thorough',
    List<String> recentTopics = const [],
    List<String> recentQuestions = const [],
    String mode = 'general',
    String cvText = '',
    String jdText = '',
    String ttsVoice = '',
    String ttsFallback = '',
    String persona = '',
  }) =>
      _callVoice(
        (extra) => _dio.post('/v1/interview/start',
            data: {
              'role': role,
              'level': level,
              'length_min': lengthMin,
              'live_speed': liveSpeed,
              'recent_topics': recentTopics,
              'recent_questions': recentQuestions,
              'mode': mode,
              if (cvText.isNotEmpty) 'cv_text': cvText,
              if (jdText.isNotEmpty) 'jd_text': jdText,
              if (ttsVoice.isNotEmpty) 'tts_voice': ttsVoice,
              if (ttsFallback.isNotEmpty) 'tts_fallback': ttsFallback,
              if (persona.isNotEmpty) 'persona': persona,
            },
            options: extra.copyWith(headers: headers, receiveTimeout: interviewTimeout)),
        ttsVoice.isNotEmpty,
      );

  /// One turn. Sends the WAV file (or no_answer=true) plus the interview state.
  Future<Map<String, dynamic>> turn({
    required Map<String, dynamic> state,
    required Map<String, String> headers,
    String? wavPath,
    bool noAnswer = false,
    String liveSpeed = 'thorough',
    List<List<int>>? speechRegions,
    String ttsVoice = '',
    String ttsFallback = '',
    Map<String, dynamic>? phoneTranscript,
  }) async {
    // On-phone Whisper: send its transcript instead of the audio (no upload, no Groq key).
    final sendAudio = wavPath != null && !noAnswer && phoneTranscript == null;
    final form = FormData.fromMap({
      'state': jsonEncode(state),
      if (phoneTranscript != null && !noAnswer) 'transcript': jsonEncode(phoneTranscript),
      if (ttsVoice.isNotEmpty) 'tts_voice': ttsVoice,
      if (ttsFallback.isNotEmpty) 'tts_fallback': ttsFallback,
      if (speechRegions != null && speechRegions.isNotEmpty && !noAnswer)
        'speech_regions': jsonEncode(speechRegions),
      'no_answer': noAnswer ? 'true' : 'false',
      'live_speed': liveSpeed,
      if (sendAudio)
        'audio': await MultipartFile.fromFile(wavPath,
            filename: 'answer.wav', contentType: DioMediaType('audio', 'wav')),
    });
    final timeouts = sendAudio
        ? await _upload(wavPath, Options(), interviewTimeout)
        : Options(receiveTimeout: interviewTimeout);
    return _callVoice(
      (extra) => _dio.post('/v1/interview/turn', data: form,
          options: extra.copyWith(headers: headers, sendTimeout: timeouts.sendTimeout,
              receiveTimeout: timeouts.receiveTimeout)),
      ttsVoice.isNotEmpty,
    );
  }

  /// Hear an interviewer voice (Settings → Interviewer voice). Gemini voices need the TTS
  /// key; the free Indian voices need no key.
  Future<Map<String, dynamic>> voicePreview({
    required String voice,
    required String text,
    required Map<String, String> headers,
  }) =>
      _callVoice(
        (extra) => _dio.post('/v1/interview/voice-preview',
            data: {'voice': voice, 'text': text},
            options: extra.copyWith(headers: headers, receiveTimeout: interviewTimeout)),
        true,
      );

  /// Speak one line in a server voice (Gemini or the free Indian one) outside an interview
  /// (Retry, Learn, Technical prep). [fallback]: the Indian voice to use if Gemini fails.
  Future<Map<String, dynamic>> say({
    required String voice,
    required String text,
    required Map<String, String> headers,
    String fallback = '',
  }) =>
      _callVoice(
        (extra) => _dio.post('/v1/interview/say',
            data: {'voice': voice, 'text': text, if (fallback.isNotEmpty) 'fallback': fallback},
            options: extra.copyWith(headers: headers, receiveTimeout: interviewTimeout)),
        true,
      );

  /// Learn > Voice training: how you spoke (pace, pauses, fillers…), no AI judge.
  Future<Map<String, dynamic>> practiceSpeech({
    required String wavPath,
    required String prompt,
    required Map<String, String> headers,
    List<List<int>>? speechRegions,
    String referenceText = '',
    Map<String, dynamic>? phoneTranscript,
  }) async {
    final form = FormData.fromMap({
      'prompt': prompt,
      // the audio still goes up (pitch analysis); the transcript just skips Groq
      if (phoneTranscript != null) 'transcript': jsonEncode(phoneTranscript),
      if (referenceText.isNotEmpty) 'reference_text': referenceText,
      if (speechRegions != null && speechRegions.isNotEmpty)
        'speech_regions': jsonEncode(speechRegions),
      'audio': await MultipartFile.fromFile(wavPath,
          filename: 'answer.wav', contentType: DioMediaType('audio', 'wav')),
    });
    final options = await _upload(wavPath, Options(headers: headers), reportTimeout);
    return _call(
      () => _dio.post('/v1/practice/speech', data: form, options: options),
      (d) => Map<String, dynamic>.from(d as Map),
    );
  }

  /// Learn randomizer: a random question from the interview topic banks (no keys).
  Future<Map<String, dynamic>> randomQuestion({required String level, String kind = 'technical',
      String? role}) =>
      _call(
        () => _dio.get('/v1/practice/random-question',
            queryParameters: {'level': level, 'kind': kind, if (role != null) 'role': role}),
        (d) => Map<String, dynamic>.from(d as Map),
      );

  /// Retry ONE answer (PRD F5): transcribe + judge it like in the report. Needs the STT
  /// and report keys (TRD §6.1 POST /v1/answers/evaluate).
  Future<Map<String, dynamic>> evaluateAnswer({
    required String wavPath,
    required String question,
    required String questionType,
    required String role,
    required String level,
    required Map<String, String> headers,
    List<List<int>>? speechRegions,
    Map<String, dynamic>? phoneTranscript,
  }) async {
    final form = FormData.fromMap({
      'question': question,
      // the audio still goes up (pitch analysis); the transcript just skips Groq
      if (phoneTranscript != null) 'transcript': jsonEncode(phoneTranscript),
      'question_type': questionType,
      'role': role,
      'level': level,
      if (speechRegions != null && speechRegions.isNotEmpty)
        'speech_regions': jsonEncode(speechRegions),
      'audio': await MultipartFile.fromFile(wavPath,
          filename: 'answer.wav', contentType: DioMediaType('audio', 'wav')),
    });
    final options = await _upload(wavPath, Options(headers: headers), reportTimeout);
    return _call(
      () => _dio.post('/v1/answers/evaluate', data: form, options: options),
      (d) => Map<String, dynamic>.from(d as Map),
    );
  }

  /// Technical prep: areas -> modules -> topic summaries (no keys).
  Future<List<Map<String, dynamic>>> techAreas() => _call(
        () => _dio.get('/v1/tech/areas'),
        (d) => [for (final a in (d as Map)['areas'] as List) Map<String, dynamic>.from(a as Map)],
      );

  /// Technical prep: one topic with key points and all questions (no keys).
  Future<Map<String, dynamic>> techTopic(String areaId, String topicId) => _call(
        () => _dio.get('/v1/tech/topics/$areaId/$topicId'),
        (d) => Map<String, dynamic>.from(d as Map),
      );

  /// Technical prep: check one spoken answer against the question's checklist.
  /// Needs the STT and report keys (like Retry).
  Future<Map<String, dynamic>> techAnswer({
    required String wavPath,
    required String areaId,
    required String topicId,
    required String questionId,
    required Map<String, String> headers,
    List<List<int>>? speechRegions,
    Map<String, dynamic>? phoneTranscript,
  }) async {
    final form = FormData.fromMap({
      'area_id': areaId,
      'topic_id': topicId,
      'question_id': questionId,
      if (speechRegions != null && speechRegions.isNotEmpty)
        'speech_regions': jsonEncode(speechRegions),
      // On-phone Whisper: only the transcript is needed here (no pitch in this check).
      if (phoneTranscript != null)
        'transcript': jsonEncode(phoneTranscript)
      else
        'audio': await MultipartFile.fromFile(wavPath,
            filename: 'answer.wav', contentType: DioMediaType('audio', 'wav')),
    });
    final options = phoneTranscript != null
        ? Options(headers: headers, receiveTimeout: reportTimeout)
        : await _upload(wavPath, Options(headers: headers), reportTimeout);
    return _call(
      () => _dio.post('/v1/tech/answer', data: form, options: options),
      (d) => Map<String, dynamic>.from(d as Map),
    );
  }

  /// Pitch, volume, trailing off for ONE answer. No API key needed (runs on our server only).
  Future<Map<String, dynamic>> analyseAcoustic({
    required String wavPath,
    required Map<String, dynamic> transcript,
  }) async {
    final form = FormData.fromMap({
      'transcript': jsonEncode(transcript),
      'audio': await MultipartFile.fromFile(wavPath,
          filename: 'answer.wav', contentType: DioMediaType('audio', 'wav')),
    });
    // No transcription here, but the same upload allowance.
    final options = await _upload(wavPath, Options(), reportTimeout);
    return _call(
      () => _dio.post('/v1/analysis/acoustic', data: form, options: options),
      (d) => Map<String, dynamic>.from(d as Map),
    );
  }

  /// The full report (scores, Fix this first, per-answer feedback).
  Future<Map<String, dynamic>> report({
    required String role,
    required String level,
    required String mode,
    required List<Map<String, dynamic>> answers,
    required Map<String, String> headers,
  }) =>
      _call(
        () => _dio.post('/v1/report',
            data: {'role': role, 'level': level, 'mode': mode, 'answers': answers},
            options: Options(headers: headers, receiveTimeout: reportTimeout)),
        (d) => Map<String, dynamic>.from(d as Map),
      );
}
