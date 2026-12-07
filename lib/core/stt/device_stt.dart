import 'dart:async';
import 'dart:io';

import 'package:flutter_whisper_ggml/flutter_whisper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// On-phone Whisper (owner 2026-12-03): an optional "transcribe on this phone" mode.
///
/// Why: privacy (Groq never hears you) and no Groq key needed for transcription.
/// Trade-off: whisper tiny.en is far less accurate than Groq's large-v3-turbo (more
/// mistakes, fewer "um"s kept), it uses the phone's CPU (heat, battery), and the model is
/// a one-time ~42 MB download. Groq stays the default.
///
/// Package: flutter_whisper_ggml (whisper.cpp, pre-built for Android, no FFmpeg bundled:
/// our recordings are already the 16 kHz mono WAV Whisper wants). Model: tiny.en q8_0,
/// nearly as accurate as the full 75 MB tiny.en at about half the size; the download is
/// checked against its SHA-256 before use.
/// Same filler-heavy prompt as the backend (groq_stt.FILLER_PROMPT): Whisper reads it as
/// earlier speech, so it keeps "um"s instead of cleaning them away.
const fillerPrompt = 'Umm, so, uh, I think, like, the main thing was, uh, you know, the API was slow, '
    'and, um, I mean, we, we fixed it.';

class DeviceStt {
  static const model = WhisperModels.tinyEnQ8_0;
  static String get sizeLabel => '${(model.sizeBytes / 1e6).round()} MB';

  /// CPU threads for one transcription. Few on purpose: less heat over a long interview,
  /// at the cost of a slower transcript (tiny is light enough).
  static const threads = 2;

  /// Free the model (~100 MB of RAM) when it hasn't been used for this long.
  static const idleRelease = Duration(minutes: 2);

  FlutterWhisper? _whisper;
  Timer? _idle;

  Future<String> _dir() async =>
      p.join((await getApplicationSupportDirectory()).path, 'whisper_models');

  Future<bool> isDownloaded() async => File(p.join(await _dir(), model.fileName)).exists();

  /// Downloads (and verifies) the model. [onProgress] gets 0..1.
  Future<void> download({void Function(double fraction)? onProgress}) async {
    await WhisperModelManager.prepare(model,
        directoryPath: await _dir(), onProgress: (pr) => onProgress?.call(pr.fraction));
  }

  /// Removes the downloaded model (Settings: turning the mode off and freeing space).
  Future<void> deleteModel() async {
    await release();
    final f = File(p.join(await _dir(), model.fileName));
    if (await f.exists()) await f.delete();
  }

  /// Transcribes a 16 kHz mono WAV. Returns the same JSON shape as the backend's Groq
  /// transcript ({text, words, segments, duration_s}), which the backend validates.
  Future<Map<String, dynamic>> transcribe(String wavPath, {required String prompt}) async {
    _idle?.cancel();
    final w = _whisper ??= await FlutterWhisper.load(
        modelPath: p.join(await _dir(), model.fileName),
        config: const WhisperModelConfig(useGpu: false));
    try {
      final r = await w.transcribeFile(wavPath,
          config: WhisperTranscribeConfig(
            language: 'en',
            threads: threads,
            tokenTimestamps: true, // word times for pauses / pace (built from tokens below)
            initialPrompt: prompt, // filler-heavy prompt: keeps "um"s, like with Groq
          ));
      return transcriptJson([
        for (final s in r.segments)
          SttSegment(s.text, s.start, s.end,
              [for (final t in s.tokens) SttToken(t.text, t.start, t.end)]),
      ], await wavDurationS(wavPath));
    } finally {
      _idle = Timer(idleRelease, () => unawaited(release()));
    }
  }

  Future<void> release() async {
    _idle?.cancel();
    final w = _whisper;
    _whisper = null;
    await w?.dispose();
  }
}

class SttToken {
  const SttToken(this.text, this.start, this.end);
  final String text;
  final Duration start, end;
}

class SttSegment {
  const SttSegment(this.text, this.start, this.end, this.tokens);
  final String text;
  final Duration start, end;
  final List<SttToken> tokens;
}

final _special = RegExp(r'^(\[_|<\|)'); // [_BEG_], [_TT_123], <|endoftext|>
final _annotation = RegExp(r'^[\[\(].*[\]\)]$'); // [BLANK_AUDIO], (coughs)

/// Whisper tokens -> words: a token that starts with a space starts a new word; special
/// tokens and annotations like [BLANK_AUDIO] are dropped. Segments stay phrase-sized on
/// purpose: the backend treats a segment start as a sentence start (it decides whether
/// "like" is a filler), so one segment per word would be wrong.
Map<String, dynamic> transcriptJson(List<SttSegment> segments, double durationS) {
  double s(Duration d) => d.inMilliseconds / 1000;
  final words = <Map<String, dynamic>>[];
  final segs = <Map<String, dynamic>>[];
  for (final seg in segments) {
    final segWords = <Map<String, dynamic>>[];
    Map<String, dynamic>? cur;
    for (final t in seg.tokens) {
      if (t.text.isEmpty || _special.hasMatch(t.text.trim())) continue;
      if (cur == null || t.text.startsWith(' ')) {
        cur = {'text': t.text.trim(), 'start': s(t.start), 'end': s(t.end)};
        segWords.add(cur);
      } else {
        cur['text'] = '${cur['text']}${t.text}';
        cur['end'] = s(t.end);
      }
    }
    segWords.removeWhere((w) => (w['text'] as String).isEmpty || _annotation.hasMatch(w['text'] as String));
    if (segWords.isEmpty) continue;
    words.addAll(segWords);
    segs.add({
      'text': segWords.map((w) => w['text']).join(' '),
      'start': segWords.first['start'],
      'end': segWords.last['end'],
    });
  }
  return {
    'text': segs.map((x) => x['text']).join(' '),
    'words': words,
    'segments': segs,
    'duration_s': durationS,
  };
}

/// Length of a 16 kHz mono 16-bit WAV (44-byte header, as WavWriter writes it).
Future<double> wavDurationS(String path) async {
  final bytes = await File(path).length();
  return bytes <= 44 ? 0 : (bytes - 44) / (16000 * 2);
}
