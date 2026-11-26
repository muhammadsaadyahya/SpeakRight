import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Writes a 16 kHz, mono, 16-bit PCM WAV file from VAD frames (TRD §4.3).
///
/// Why we write WAV ourselves: the `vad` package owns the microphone and
/// hands us every audio frame as doubles in -1..1. A WAV file is just a
/// 44-byte header followed by those samples as 16-bit integers, so no extra
/// recorder package is needed (and no second component fights over the mic).
///
/// The header contains the file size, which we only know at the end. So we
/// write a header with size 0 first, append samples, and patch the two size
/// fields in [close].
class WavWriter {
  WavWriter._(this.file, this._raf);

  static const int sampleRate = 16000;
  static const int channels = 1;
  static const int bitsPerSample = 16;
  static const int headerBytes = 44;

  final File file;
  final RandomAccessFile _raf;
  int _dataBytes = 0;
  bool _closed = false;

  // Frames arrive ~31 times a second; chaining the writes keeps them in order.
  Future<void> _pending = Future.value();

  int get dataBytes => _dataBytes;
  Duration get duration =>
      Duration(microseconds: (_dataBytes ~/ 2) * 1000000 ~/ sampleRate);

  static Future<WavWriter> open(String path) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final raf = await file.open(mode: FileMode.write);
    await raf.writeFrom(buildHeader(0));
    return WavWriter._(file, raf);
  }

  /// Append samples (doubles in -1..1). Safe to call without awaiting.
  Future<void> addSamples(List<double> samples) {
    if (_closed) return _pending;
    final bytes = floatsToPcm16(samples);
    _dataBytes += bytes.length;
    _pending = _pending.then((_) => _raf.writeFrom(bytes));
    return _pending;
  }

  /// Finish the file: wait for pending writes, then patch the size fields.
  Future<File> close() async {
    if (_closed) return file;
    _closed = true;
    await _pending;
    final sizes = ByteData(4);
    sizes.setUint32(0, 36 + _dataBytes, Endian.little); // RIFF chunk size
    await _raf.setPosition(4);
    await _raf.writeFrom(sizes.buffer.asUint8List());
    sizes.setUint32(0, _dataBytes, Endian.little); // data chunk size
    await _raf.setPosition(40);
    await _raf.writeFrom(sizes.buffer.asUint8List());
    await _raf.close();
    return file;
  }

  /// Standard 44-byte PCM WAV header.
  static Uint8List buildHeader(int dataBytes) {
    const byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    const blockAlign = channels * bitsPerSample ~/ 8;
    final b = ByteData(headerBytes);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        b.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    b.setUint32(4, 36 + dataBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    b.setUint32(16, 16, Endian.little); // fmt chunk size
    b.setUint16(20, 1, Endian.little); // 1 = PCM
    b.setUint16(22, channels, Endian.little);
    b.setUint32(24, sampleRate, Endian.little);
    b.setUint32(28, byteRate, Endian.little);
    b.setUint16(32, blockAlign, Endian.little);
    b.setUint16(34, bitsPerSample, Endian.little);
    ascii(36, 'data');
    b.setUint32(40, dataBytes, Endian.little);
    return b.buffer.asUint8List();
  }

  /// -1..1 doubles → little-endian signed 16-bit. Out-of-range values are clipped.
  static Uint8List floatsToPcm16(List<double> samples) {
    final out = ByteData(samples.length * 2);
    for (var i = 0; i < samples.length; i++) {
      final v = math.max(-1.0, math.min(1.0, samples[i]));
      out.setInt16(i * 2, (v * 32767).round(), Endian.little);
    }
    return out.buffer.asUint8List();
  }
}
