import 'package:digital_footprint_cleaner/data/secure_credential_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySecureStorage implements SecureKeyValueStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}

void main() {
  group('GmailCredentialStore', () {
    late _MemorySecureStorage storage;
    late GmailCredentialStore credentials;

    setUp(() {
      storage = _MemorySecureStorage();
      credentials = GmailCredentialStore(storage: storage);
    });

    test('saves and reads the serialized credentials using a fixed key',
        () async {
      const serialized = '{"access_token":"sample","refresh_token":"sample"}';

      await credentials.save(serialized);

      expect(await credentials.read(), serialized);
      expect(storage.values, {
        'gmail_oauth_credentials_v1': serialized,
      });
    });

    test('rejects empty credentials', () async {
      await expectLater(credentials.save('  '), throwsArgumentError);
      expect(storage.values, isEmpty);
    });

    test('clears only the Gmail credential entry', () async {
      storage.values['unrelated'] = 'keep';
      await credentials.save('serialized');

      await credentials.clear();

      expect(await credentials.read(), isNull);
      expect(storage.values, {'unrelated': 'keep'});
    });
  });
}
