import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// The premium interviewer voice arriving in the same response as the reply
/// (TRD §6.1, week 4): line 1 = the usual JSON body, then {"pcm": base64} chunks, then
/// {"end": true} or {"tts_error": {...}}. Raw PCM, 16-bit little-endian mono.
class VoiceStream {
  VoiceStream(this.sampleRate, this.pcm, this.error);
  final int sampleRate;
  final Stream<Uint8List> pcm;

  /// Completes with an error code (e.g. TTS_RATE_LIMITED) if Gemini failed, else null.
  final Future<String?> error;
}

/// Reads an NDJSON body: returns the first line as the reply map and, when it announces
/// audio, attaches a [VoiceStream] under the key "_voice". A plain JSON body (no voice
/// asked for, or an older server) comes back unchanged.
Future<Map<String, dynamic>> readMaybeVoice(ResponseBody body) async {
  final lines = body.stream
      .cast<List<int>>()
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .where((l) => l.trim().isNotEmpty);
  final it = StreamIterator(lines);
  if (!await it.moveNext()) throw const FormatException('empty response');
  final first = Map<String, dynamic>.from(jsonDecode(it.current) as Map);
  final audio = first['audio'];
  if (audio is! Map) {
    await it.cancel();
    return first;
  }
  final pcm = StreamController<Uint8List>();
  final error = Completer<String?>();
  () async {
    try {
      while (await it.moveNext()) {
        final m = jsonDecode(it.current) as Map;
        if (m['pcm'] is String) {
          pcm.add(base64Decode(m['pcm'] as String));
        } else if (m['tts_error'] is Map) {
          error.complete('${(m['tts_error'] as Map)['code']}');
          break;
        } else if (m['end'] == true) {
          break;
        }
      }
    } catch (_) {
      if (!error.isCompleted) error.complete('TTS_STREAM_BROKEN');
    } finally {
      if (!error.isCompleted) error.complete(null);
      await pcm.close();
      await it.cancel();
    }
  }();
  first['_voice'] = VoiceStream((audio['sample_rate'] as num?)?.toInt() ?? 24000, pcm.stream, error.future);
  return first;
}
