import 'package:flutter_test/flutter_test.dart';

import 'package:digital_footprint_cleaner/domain/google_mailbox_linker.dart';
import 'package:digital_footprint_cleaner/domain/mailbox_identity.dart';

void main() {
  group('GoogleMailboxLinker', () {
    late _FakeProvider provider;
    late _FakeVerifier verifier;
    late _FakeNonceGenerator nonceGenerator;
    late GoogleMailboxLinker linker;

    setUp(() {
      provider = _FakeProvider();
      verifier = _FakeVerifier();
      nonceGenerator = _FakeNonceGenerator();
      linker = GoogleMailboxLinker(
        provider: provider,
        verifier: verifier,
        nonceGenerator: nonceGenerator,
      );
    });

    test('authenticates and verifies the requested mailbox before linking',
        () async {
      final identity = _verifiedIdentity('owner@example.com');
      verifier.identityToReturn = identity;

      final result = await linker.link(
        requestedEmail: '  owner@example.com  ',
      );

      expect(result, same(identity));
      expect(provider.receivedNonce, 'test-secure-nonce');
      expect(verifier.receivedToken, 'opaque-id-token');
      expect(verifier.receivedEmail, 'owner@example.com');
      expect(verifier.receivedNonce, 'test-secure-nonce');
    });

    test('rejects an empty requested address before authentication', () async {
      await expectLater(
        linker.link(requestedEmail: '  '),
        throwsA(
          isA<MailboxOwnershipException>().having(
            (error) => error.failure,
            'failure',
            MailboxOwnershipFailure.missingRequestedEmail,
          ),
        ),
      );

      expect(provider.authenticateCalls, 0);
      expect(verifier.verifyCalls, 0);
    });

    test('rejects user cancellation without invoking the verifier', () async {
      provider.tokenToReturn = null;

      await expectLater(
        linker.link(requestedEmail: 'owner@example.com'),
        throwsA(
          isA<MailboxAuthenticationException>().having(
            (error) => error.failure,
            'failure',
            MailboxAuthenticationFailure.cancelled,
          ),
        ),
      );

      expect(verifier.verifyCalls, 0);
    });

    test('rejects an empty ID token', () async {
      provider.tokenToReturn = '   ';

      await expectLater(
        linker.link(requestedEmail: 'owner@example.com'),
        throwsA(
          isA<MailboxAuthenticationException>().having(
            (error) => error.failure,
            'failure',
            MailboxAuthenticationFailure.missingIdentityToken,
          ),
        ),
      );

      expect(verifier.verifyCalls, 0);
    });

    test('rejects a verifier result for a different mailbox', () async {
      verifier.identityToReturn = _verifiedIdentity('other@example.com');

      await expectLater(
        linker.link(requestedEmail: 'owner@example.com'),
        throwsA(
          isA<MailboxAuthenticationException>().having(
            (error) => error.failure,
            'failure',
            MailboxAuthenticationFailure.identityEmailMismatch,
          ),
        ),
      );
    });

    test('disconnect delegates to the identity provider', () async {
      await linker.disconnect();

      expect(provider.signOutCalls, 1);
    });
  });
}

VerifiedMailboxIdentity _verifiedIdentity(String email) {
  return VerifiedMailboxIdentity.fromValidatedProviderClaims(
    requestedEmail: email,
    provider: 'google',
    subject: 'stable-google-subject',
    providerEmail: email,
    providerEmailVerified: true,
  );
}

class _FakeProvider implements GoogleIdentityProvider {
  String? tokenToReturn = 'opaque-id-token';
  String? receivedNonce;
  int authenticateCalls = 0;
  int signOutCalls = 0;

  @override
  Future<String?> authenticate({required String nonce}) async {
    authenticateCalls++;
    receivedNonce = nonce;
    return tokenToReturn;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakeVerifier implements GoogleIdTokenVerifier {
  VerifiedMailboxIdentity identityToReturn =
      _verifiedIdentity('owner@example.com');
  String? receivedToken;
  String? receivedEmail;
  String? receivedNonce;
  int verifyCalls = 0;

  @override
  Future<VerifiedMailboxIdentity> verify({
    required String idToken,
    required String requestedEmail,
    required String expectedNonce,
  }) async {
    verifyCalls++;
    receivedToken = idToken;
    receivedEmail = requestedEmail;
    receivedNonce = expectedNonce;
    return identityToReturn;
  }
}

class _FakeNonceGenerator implements MailboxNonceGenerator {
  @override
  String createNonce() => 'test-secure-nonce';
}
