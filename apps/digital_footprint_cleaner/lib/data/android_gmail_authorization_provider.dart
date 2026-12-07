import 'package:flutter/services.dart';

/// The only Gmail scope requested by the Android authorization POC.
const gmailReadOnlyScope = 'https://www.googleapis.com/auth/gmail.readonly';

/// Result of an explicit Gmail authorization attempt.
/// No OAuth access token is exposed to Dart or persisted by this POC.
class GmailAuthorizationGrant {
  const GmailAuthorizationGrant({
    required this.email,
    required this.grantedScopes,
  });

  final String email;
  final List<String> grantedScopes;
}

/// Android bridge for Google AuthorizationClient.
/// This is intentionally separate from the identity-only OIDC provider.
class AndroidGmailAuthorizationProvider {
  AndroidGmailAuthorizationProvider({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel(
              'digital_footprint_cleaner/google_identity',
            );

  final MethodChannel _channel;

  Future<void> revokeAccess({required String email}) async {
    final account = email.trim();
    if (account.isEmpty || !account.contains('@')) {
      throw ArgumentError.value(
        email,
        'email',
        'A verified email address is required.',
      );
    }
    await _channel.invokeMethod<void>(
      'revokeGoogleAccess',
      <String, Object>{'email': account},
    );
  }

  Future<GmailAuthorizationGrant?> authorizeReadOnly({
    required String expectedEmail,
  }) async {
    final email = expectedEmail.trim();
    if (email.isEmpty || !email.contains('@')) {
      throw ArgumentError.value(
        expectedEmail,
        'expectedEmail',
        'A verified email address is required.',
      );
    }

    final response = await _channel.invokeMapMethod<String, Object?>(
      'authorizeGmailReadOnly',
      <String, Object>{'expectedEmail': email},
    );
    if (response == null) {
      throw PlatformException(
        code: 'invalid_authorization_response',
        message: 'Google returned no authorization result.',
      );
    }
    if (response['cancelled'] == true) return null;
    if (response['authorized'] != true ||
        response['accessTokenPresent'] != true) {
      throw PlatformException(
        code: 'invalid_authorization_response',
        message: 'Gmail authorization was not confirmed.',
      );
    }

    final grantedScopes = (response['grantedScopes'] as List<Object?>?)
            ?.whereType<String>()
            .toList(growable: false) ??
        const <String>[];
    if (!grantedScopes.contains(gmailReadOnlyScope)) {
      throw PlatformException(
        code: 'scope_not_granted',
        message: 'The Gmail read-only scope was not granted.',
      );
    }

    final authorizedEmail = response['email'];
    if (authorizedEmail is! String ||
        authorizedEmail.trim().toLowerCase() != email.toLowerCase()) {
      throw PlatformException(
        code: 'account_mismatch',
        message: 'The authorized account does not match the verified address.',
      );
    }

    return GmailAuthorizationGrant(
      email: authorizedEmail.trim(),
      grantedScopes: grantedScopes,
    );
  }
}
