import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Minimal key-value contract so credential storage can be tested without
/// invoking platform channels.
abstract interface class SecureKeyValueStorage {
  Future<String?> read({required String key});

  Future<void> write({required String key, required String value});

  Future<void> delete({required String key});
}

/// Platform-backed adapter for the operating system's secure storage.
class FlutterSecureKeyValueStorage implements SecureKeyValueStorage {
  FlutterSecureKeyValueStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

/// Stores the serialized Gmail OAuth credential payload locally.
///
/// This class does not implement OAuth, refresh tokens, or account linking.
/// Callers must never log the serialized value or send it to the backend.
class GmailCredentialStore {
  GmailCredentialStore({required SecureKeyValueStorage storage})
      : _storage = storage;

  static const _credentialKey = 'gmail_oauth_credentials_v1';

  final SecureKeyValueStorage _storage;

  Future<void> save(String serializedCredentials) async {
    if (serializedCredentials.trim().isEmpty) {
      throw ArgumentError.value(
        serializedCredentials,
        'serializedCredentials',
        'Credentials must not be empty.',
      );
    }

    await _storage.write(
      key: _credentialKey,
      value: serializedCredentials,
    );
  }

  Future<String?> read() => _storage.read(key: _credentialKey);

  Future<void> clear() => _storage.delete(key: _credentialKey);
}
