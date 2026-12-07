import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/google_mailbox_linker.dart';
import 'android_credential_manager_identity_provider.dart';
import 'android_gmail_authorization_provider.dart';
import 'google_oidc_id_token_verifier.dart';
import 'secure_mailbox_nonce_generator.dart';

/// Public Google OAuth configuration embedded at build time.
///
/// This is an OAuth client ID, not a client secret. Never put client secrets
/// or private signing material in a Flutter application or --dart-define.
const googleWebServerClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
);

/// Creates the Android identity-only Google login composition.
///
/// The Web OAuth client ID is intentionally used as Credential Manager's
/// serverClientId and as the ID-token audience. Gmail scopes are not requested.
/// Returns null on unsupported platforms or when the public client ID has not
/// been supplied to the build.
class GoogleIdentityRuntime {
  const GoogleIdentityRuntime._();

  static AndroidGmailAuthorizationProvider? createGmailAuthorizationForCurrentPlatform({
    bool isWeb = kIsWeb,
    TargetPlatform? platform,
  }) {
    final currentPlatform = platform ?? defaultTargetPlatform;
    if (isWeb || currentPlatform != TargetPlatform.android) {
      return null;
    }
    return AndroidGmailAuthorizationProvider();
  }

  static GoogleMailboxLinker? createForCurrentPlatform({
    bool isWeb = kIsWeb,
    TargetPlatform? platform,
    String webClientId = googleWebServerClientId,
    GoogleJwksSource? jwksSource,
    MethodChannel? channel,
  }) {
    final currentPlatform = platform ?? defaultTargetPlatform;
    if (isWeb || currentPlatform != TargetPlatform.android) {
      return null;
    }

    final clientId = webClientId.trim();
    if (clientId.isEmpty) {
      return null;
    }

    return GoogleMailboxLinker(
      provider: AndroidCredentialManagerIdentityProvider(
        serverClientId: clientId,
        channel: channel,
      ),
      verifier: GoogleOidcIdTokenVerifier(
        clientId: clientId,
        jwksSource: jwksSource ?? GoogleHttpJwksSource(),
      ),
      nonceGenerator: SecureMailboxNonceGenerator(),
    );
  }
}
