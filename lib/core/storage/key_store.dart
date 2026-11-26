import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Which capability a key belongs to (TRD §3: one interface per capability).
enum ProviderKey {
  stt('groq_api_key'), // Groq: speech-to-text
  llm('gemini_api_key'); // Gemini: interviewer + report

  const ProviderKey(this.storageName);
  final String storageName;
}

/// User API keys live ONLY here (TRD §8).
///
/// flutter_secure_storage encrypts them with a key held by the Android
/// Keystore. Never copy a key into SQLite, files, logs or printed state.
class KeyStore {
  KeyStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  Future<String?> read(ProviderKey k) => _storage.read(key: k.storageName);

  Future<void> write(ProviderKey k, String value) =>
      _storage.write(key: k.storageName, value: value.trim());

  /// "Delete my key" (PRD US-1.4).
  Future<void> delete(ProviderKey k) => _storage.delete(key: k.storageName);

  Future<bool> has(ProviderKey k) async => (await read(k))?.isNotEmpty ?? false;
}
