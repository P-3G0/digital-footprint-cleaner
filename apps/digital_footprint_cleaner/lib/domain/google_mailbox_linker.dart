import 'mailbox_identity.dart';

/// Authentication failures that do not expose provider responses or tokens.
enum MailboxAuthenticationFailure {
  cancelled,
  missingIdentityToken,
  identityEmailMismatch,
}

/// Safe, user-presentable authentication failure.
class MailboxAuthenticationException implements Exception {
  const MailboxAuthenticationException(this.failure);

  final MailboxAuthenticationFailure failure;

  @override
  String toString() => 'MailboxAuthenticationException: $failure';
}

/// Generates a cryptographically unpredictable OIDC nonce.
///
/// The production implementation must use a secure random source. It must
/// never use a timestamp, email address, device identifier, or ordinary
/// pseudo-random generator as the nonce.
abstract interface class MailboxNonceGenerator {
  String createNonce();
}

/// Starts Google identity authentication only; it must not request Gmail
/// message scopes. The provider SDK is responsible for its supported OAuth
/// state/PKCE protections and must bind the supplied nonce to the ID token.
abstract interface class GoogleIdentityProvider {
  /// Returns the raw OIDC ID token, or null when the user cancels.
  ///
  /// Implementations must not log or persist the token.
  Future<String?> authenticate({required String nonce});

  Future<void> signOut();
}

/// Validates the ID token cryptographically and checks issuer, audience,
/// expiry, nonce, subject, email and email_verified before returning identity.
///
/// Implementations must not treat decoding JWT claims as signature
/// verification and must not send the token to this application's backend.
abstract interface class GoogleIdTokenVerifier {
  Future<VerifiedMailboxIdentity> verify({
    required String idToken,
    required String requestedEmail,
    required String expectedNonce,
  });
}

/// Coordinates identity authentication and ownership verification.
///
/// This class deliberately does not request Gmail API authorization. Gmail
/// read-only access remains a separate, explicit user action.
class GoogleMailboxLinker {
  const GoogleMailboxLinker({
    required GoogleIdentityProvider provider,
    required GoogleIdTokenVerifier verifier,
    required MailboxNonceGenerator nonceGenerator,
  })  : _provider = provider,
        _verifier = verifier,
        _nonceGenerator = nonceGenerator;

  final GoogleIdentityProvider _provider;
  final GoogleIdTokenVerifier _verifier;
  final MailboxNonceGenerator _nonceGenerator;

  Future<VerifiedMailboxIdentity> link({
    required String requestedEmail,
  }) async {
    final email = requestedEmail.trim();
    if (email.isEmpty) {
      throw const MailboxOwnershipException(
        MailboxOwnershipFailure.missingRequestedEmail,
      );
    }

    final nonce = _nonceGenerator.createNonce();
    if (nonce.trim().isEmpty) {
      throw StateError('The nonce generator returned an empty nonce.');
    }

    final idToken = await _provider.authenticate(nonce: nonce);
    if (idToken == null) {
      throw const MailboxAuthenticationException(
        MailboxAuthenticationFailure.cancelled,
      );
    }
    if (idToken.trim().isEmpty) {
      throw const MailboxAuthenticationException(
        MailboxAuthenticationFailure.missingIdentityToken,
      );
    }

    final identity = await _verifier.verify(
      idToken: idToken,
      requestedEmail: email,
      expectedNonce: nonce,
    );

    if (identity.email.trim().toLowerCase() != email.toLowerCase()) {
      throw const MailboxAuthenticationException(
        MailboxAuthenticationFailure.identityEmailMismatch,
      );
    }

    return identity;
  }

  /// Ends the provider session. Credential deletion is handled separately by
  /// the credential-store lifecycle once token persistence is implemented.
  Future<void> disconnect() => _provider.signOut();
}
