import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../interview/interview_controller.dart' show recordingsDirProvider;

/// Sample rate and raw 16-bit PCM from a WAV file (our recordings: 16 kHz mono PCM16).
/// Reads the RIFF chunks instead of assuming a 44-byte header.
({int rate, Uint8List pcm})? wavToPcm(Uint8List bytes) {
  if (bytes.length < 12 || String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') return null;
  final data = ByteData.sublistView(bytes);
  var rate = 16000;
  var i = 12;
  while (i + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(i, i + 4));
    final size = data.getUint32(i + 4, Endian.little);
    if (id == 'fmt ' && i + 16 <= bytes.length) rate = data.getUint32(i + 12, Endian.little);
    if (id == 'data') {
      final end = (i + 8 + size).clamp(i + 8, bytes.length);
      return (rate: rate, pcm: Uint8List.sublistView(bytes, i + 8, end));
    }
    i += 8 + size + (size.isOdd ? 1 : 0);
  }
  return null;
}

/// "Listen to your answer" (owner decision 2026-11-30): hearing yourself is the reason
/// recordings are kept for a few days. Plays through the same PCM player as the Gemini
/// voice, so no extra audio package.
class ListenToAnswer extends ConsumerStatefulWidget {
  const ListenToAnswer({super.key, required this.sessionId, required this.answer});
  final String sessionId;
  final Map<String, dynamic> answer;
  @override
  ConsumerState<ListenToAnswer> createState() => _ListenToAnswerState();
}

class _ListenToAnswerState extends ConsumerState<ListenToAnswer> {
  late final _player = ref.read(voicePlayerProvider); // kept for dispose
  late final Future<({String? path, bool deleted})> _rec = _load();
  bool _playing = false;

  Future<({String? path, bool deleted})> _load() async {
    final repo = await ref.read(sessionRepositoryProvider.future);
    final turnId = await repo.turnIdFor(widget.sessionId, widget.answer);
    if (turnId == null) return (path: null, deleted: false);
    return repo.recordingOf(turnId);
  }

  Future<void> _toggle(String rel) async {
    if (_playing) {
      await _player.stop();
      if (mounted) setState(() => _playing = false);
      return;
    }
    final docs = await ref.read(recordingsDirProvider)();
    final f = File(p.join(docs, rel));
    if (!await f.exists()) return;
    final wav = wavToPcm(await f.readAsBytes());
    if (wav == null) return;
    setState(() => _playing = true);
    await _player.play(Stream.value(wav.pcm), sampleRate: wav.rate);
    if (mounted) setState(() => _playing = false);
  }

  @override
  void dispose() {
    if (_playing) _player.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _rec,
        builder: (context, snap) {
          final r = snap.data;
          if (r == null || (r.path == null && !r.deleted)) return const SizedBox.shrink();
          if (r.deleted) {
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Recording deleted (auto-delete in Settings).', style: context.tt.bodySmall),
            );
          }
          return Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _toggle(r.path!),
              icon: Icon(_playing ? Icons.stop_circle_rounded : Icons.play_circle_fill_rounded,
                  color: context.cs.primary),
              label: Text(_playing ? 'Stop' : 'Listen to your answer'),
            ),
          );
        },
      );
}
