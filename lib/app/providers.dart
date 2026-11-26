import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/key_store.dart';
import '../providers/tts/flutter_tts_provider.dart';
import '../providers/tts/tts_provider.dart';

/// App-wide singletons. Tests override these with fakes.
final keyStoreProvider = Provider<KeyStore>((ref) => KeyStore());

final ttsProvider = Provider<TtsProvider>((ref) {
  final tts = FlutterTtsProvider();
  ref.onDispose(tts.dispose);
  return tts;
});
