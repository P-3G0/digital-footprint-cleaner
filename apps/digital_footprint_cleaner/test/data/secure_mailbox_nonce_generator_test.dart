import 'package:digital_footprint_cleaner/data/secure_mailbox_nonce_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SecureMailboxNonceGenerator', () {
    late SecureMailboxNonceGenerator generator;

    setUp(() {
      generator = SecureMailboxNonceGenerator();
    });

    test('creates a 256-bit base64url nonce without padding', () {
      final nonce = generator.createNonce();

      expect(nonce, hasLength(43));
      expect(nonce, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
    });

    test('creates a fresh nonce for each authentication attempt', () {
      final nonces = List<String>.generate(32, (_) => generator.createNonce());

      expect(nonces.toSet(), hasLength(nonces.length));
    });
  });
}
