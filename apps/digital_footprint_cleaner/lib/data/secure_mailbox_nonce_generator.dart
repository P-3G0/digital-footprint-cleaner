import 'dart:convert';
import 'dart:math';

import '../domain/google_mailbox_linker.dart';

/// Production nonce generator backed by Dart's cryptographically secure RNG.
///
/// Each nonce contains 256 bits of random data and is encoded as unpadded
/// base64url, making it suitable for OIDC protocol parameters. Never replace
/// [Random.secure] with [Random] or derive nonce material from user/device data.
class SecureMailboxNonceGenerator implements MailboxNonceGenerator {
  SecureMailboxNonceGenerator() : _random = Random.secure();

  final Random _random;

  @override
  String createNonce() {
    final bytes = List<int>.generate(
      32,
      (_) => _random.nextInt(256),
      growable: false,
    );
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}
