import 'package:flutter/services.dart';

import '../domain/google_mailbox_linker.dart';

/// Android-only Google identity adapter backed by native Credential Manager.
///
/// This adapter requests an ID token only. It does not request Gmail scopes,
/// persist credentials, or send tokens to the application's backend.
class AndroidCredentialManagerIdentityProvider
    implements GoogleIdentityProvider {
  AndroidCredentialManagerIdentityProvider({
    required this.serverClientId,
    MethodChannel? channel,
  }) : _channel = channel ?? _defaultChannel;

  static const MethodChannel _defaultChannel = MethodChannel(
    'digital_footprint_cleaner/google_identity',
  );

  final String serverClientId;
  final MethodChannel _channel;

  @override
  Future<String?> authenticate({required String nonce}) async {
    if (nonce.trim().isEmpty) {
      throw ArgumentError.value(nonce, 'nonce', 'Must not be empty.');
    }
    if (serverClientId.trim().isEmpty) {
      throw StateError('Google server client ID is not configured.');
    }

    // Preserve native failure codes: treating every cancellation-like
    // response as a user cancellation hid which Credential Manager flow failed.
    return _channel.invokeMethod<String>(
      'authenticate',
      <String, Object>{
        'nonce': nonce,
        'serverClientId': serverClientId,
      },
    );
  }

  @override
  Future<void> signOut() async {
    await _channel.invokeMethod<void>('clearCredentialState');
  }
}
