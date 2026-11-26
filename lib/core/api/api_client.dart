import 'dart:convert';

import 'package:dio/dio.dart';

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
  }) =>
      _call(
        () => _dio.post('/v1/interview/start',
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
            },
            options: Options(headers: headers, receiveTimeout: interviewTimeout)),
        (d) => Map<String, dynamic>.from(d as Map),
      );

  /// One turn. Sends the WAV file (or no_answer=true) plus the interview state.
  Future<Map<String, dynamic>> turn({
    required Map<String, dynamic> state,
    required Map<String, String> headers,
    String? wavPath,
    bool noAnswer = false,
    String liveSpeed = 'thorough',
    List<List<int>>? speechRegions,
  }) async {
    final form = FormData.fromMap({
      'state': jsonEncode(state),
      if (speechRegions != null && speechRegions.isNotEmpty && !noAnswer)
        'speech_regions': jsonEncode(speechRegions),
      'no_answer': noAnswer ? 'true' : 'false',
      'live_speed': liveSpeed,
      if (wavPath != null && !noAnswer)
        'audio': await MultipartFile.fromFile(wavPath,
            filename: 'answer.wav', contentType: DioMediaType('audio', 'wav')),
    });
    return _call(
      () => _dio.post('/v1/interview/turn', data: form,
          options: Options(headers: headers, receiveTimeout: interviewTimeout)),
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
    return _call(
      () => _dio.post('/v1/analysis/acoustic', data: form,
          options: Options(receiveTimeout: reportTimeout)),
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
