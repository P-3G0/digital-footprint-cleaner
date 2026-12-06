/// Failures raised when a provider identity cannot prove mailbox ownership.
enum MailboxOwnershipFailure {
  missingRequestedEmail,
  missingProvider,
  missingSubject,
  missingProviderEmail,
  providerEmailNotVerified,
  emailMismatch,
}

/// A failed mailbox ownership check.
///
/// This is a safe, user-presentable failure category. Never include OAuth
/// tokens or raw provider responses in this exception.
class MailboxOwnershipException implements Exception {
  const MailboxOwnershipException(this.failure);

  final MailboxOwnershipFailure failure;

  @override
  String toString() => 'MailboxOwnershipException: $failure';
}

/// An email identity returned by a provider adapter only after that adapter
/// has validated the OIDC response (signature, issuer, audience, expiry,
/// state and nonce as applicable).
///
/// This value alone does not grant Gmail API access. Gmail authorization must
/// be requested separately with the minimum read-only scope.
class VerifiedMailboxIdentity {
  const VerifiedMailboxIdentity._({
    required this.provider,
    required this.subject,
    required this.email,
  });

  /// Creates a verified identity only when the provider's validated claims
  /// attest that the requested address is verified and matches.
  ///
  /// The caller MUST validate the provider's OIDC response before calling
  /// this method. A caller-supplied boolean is not a substitute for validating
  /// a signed provider response.
  factory VerifiedMailboxIdentity.fromValidatedProviderClaims({
    required String requestedEmail,
    required String provider,
    required String subject,
    required String providerEmail,
    required bool providerEmailVerified,
  }) {
    final requested = requestedEmail.trim();
    final normalizedProvider = provider.trim();
    final stableSubject = subject.trim();
    final attestedEmail = providerEmail.trim();

    if (requested.isEmpty) {
      throw const MailboxOwnershipException(
        MailboxOwnershipFailure.missingRequestedEmail,
      );
    }
    if (normalizedProvider.isEmpty) {
      throw const MailboxOwnershipException(
        MailboxOwnershipFailure.missingProvider,
      );
    }
    if (stableSubject.isEmpty) {
      throw const MailboxOwnershipException(
        MailboxOwnershipFailure.missingSubject,
      );
    }
    if (attestedEmail.isEmpty) {
      throw const MailboxOwnershipException(
        MailboxOwnershipFailure.missingProviderEmail,
      );
    }
    if (!providerEmailVerified) {
      throw const MailboxOwnershipException(
        MailboxOwnershipFailure.providerEmailNotVerified,
      );
    }
    if (requested.toLowerCase() != attestedEmail.toLowerCase()) {
      throw const MailboxOwnershipException(
        MailboxOwnershipFailure.emailMismatch,
      );
    }

    return VerifiedMailboxIdentity._(
      provider: normalizedProvider,
      subject: stableSubject,
      email: attestedEmail,
    );
  }

  /// Provider identifier, for example "google".
  final String provider;

  /// Stable provider subject identifier. Do not replace this with email.
  final String subject;

  /// Email address attested as verified by the provider.
  final String email;
}
