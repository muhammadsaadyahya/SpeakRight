import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:speakright/core/storage/key_store.dart';
import 'package:speakright/features/interview/mic/mic_stream.dart';
import 'package:speakright/providers/tts/tts_provider.dart';

/// A mic you can push scripted frames into.
class FakeMicStream implements MicStream {
  final _frames = StreamController<MicFrame>.broadcast();
  final _errors = StreamController<String>.broadcast();
  bool opened = false, closed = false, paused = true;
  int resumes = 0;
  void Function()? onResume;

  @override
  Stream<MicFrame> get frames => _frames.stream;
  @override
  Stream<String> get errors => _errors.stream;
  @override
  Future<void> open() async => opened = true;
  @override
  Future<void> resume() async {
    paused = false;
    resumes++;
    onResume?.call();
  }

  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> close() async => closed = true;

  /// Push [ms] of 32 ms frames at speech probability [p] (only while resumed).
  Future<void> emit(double p, int ms) async {
    for (var t = 0; t < ms; t += 32) {
      if (paused) return;
      _frames.add((isSpeech: p, frame: List.filled(512, p > 0.5 ? 0.2 : 0.001)));
      await Future<void>.delayed(Duration.zero);
    }
  }
}

class FakeTts implements TtsProvider {
  final _events = StreamController<TtsEvent>.broadcast();
  final spoken = <String>[];

  @override
  Stream<TtsEvent> get events => _events.stream;
  @override
  Future<void> speak(String text, {TtsVoice? voice, double rate = 1.0}) async {
    spoken.add(text);
    _events.add(const TtsEvent(TtsEventType.started));
    await Future<void>.delayed(Duration.zero);
    _events.add(const TtsEvent(TtsEventType.completed));
  }

  @override
  Future<void> stop() async {}
  @override
  Future<List<TtsVoice>> voices() async => const [];
  @override
  Future<void> dispose() async {}
}

class MemoryKeyStore extends KeyStore {
  MemoryKeyStore([Map<ProviderKey, String>? initial])
      : _m = {...?initial},
        super(const FlutterSecureStorage());
  final Map<ProviderKey, String> _m;

  @override
  Future<String?> read(ProviderKey k) async => _m[k];
  @override
  Future<void> write(ProviderKey k, String value) async => _m[k] = value;
  @override
  Future<void> delete(ProviderKey k) async => _m.remove(k);
}

/// Plays the backend for dio: route → (status, json body). Records requests.
class FakeBackend implements HttpClientAdapter {
  FakeBackend(this.routes);
  final Map<String, (int, Object) Function(RequestOptions)> routes;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    requests.add(o);
    await body?.drain<void>(); // read uploads fully so the file is closed (Windows locks it)
    final route = routes[o.path];
    if (route == null) return ResponseBody.fromString('{"error":{"code":"NOT_FOUND","message":"x"}}', 404,
        headers: {Headers.contentTypeHeader: ['application/json']});
    final (status, json) = route(o);
    return ResponseBody.fromString(jsonEncode(json), status,
        headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}
