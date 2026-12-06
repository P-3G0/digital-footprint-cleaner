import 'package:digital_footprint_cleaner/domain/mailbox_identity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VerifiedMailboxIdentity', () {
    test('accepts a verified matching provider identity', () {
      final identity = VerifiedMailboxIdentity.fromValidatedProviderClaims(
        requestedEmail: 'person@example.com',
        provider: 'google',
        subject: 'provider-subject-123',
        providerEmail: 'person@example.com',
        providerEmailVerified: true,
      );

      expect(identity.provider, 'google');
      expect(identity.subject, 'provider-subject-123');
      expect(identity.email, 'person@example.com');
    });

    test('trims surrounding whitespace and compares email case-insensitively',
        () {
      final identity = VerifiedMailboxIdentity.fromValidatedProviderClaims(
        requestedEmail: ' Person@Example.com ',
        provider: ' google ',
        subject: ' subject-1 ',
        providerEmail: 'person@example.COM ',
        providerEmailVerified: true,
      );

      expect(identity.provider, 'google');
      expect(identity.subject, 'subject-1');
      expect(identity.email, 'person@example.COM');
    });

    test('rejects an address that the provider has not verified', () {
      expect(
        () => VerifiedMailboxIdentity.fromValidatedProviderClaims(
          requestedEmail: 'person@example.com',
          provider: 'google',
          subject: 'subject-1',
          providerEmail: 'person@example.com',
          providerEmailVerified: false,
        ),
        throwsA(
          isA<MailboxOwnershipException>().having(
            (error) => error.failure,
            'failure',
            MailboxOwnershipFailure.providerEmailNotVerified,
          ),
        ),
      );
    });

    test('rejects an address mismatch', () {
      expect(
        () => VerifiedMailboxIdentity.fromValidatedProviderClaims(
          requestedEmail: 'victim@example.com',
          provider: 'google',
          subject: 'subject-1',
          providerEmail: 'attacker@example.com',
          providerEmailVerified: true,
        ),
        throwsA(
          isA<MailboxOwnershipException>().having(
            (error) => error.failure,
            'failure',
            MailboxOwnershipFailure.emailMismatch,
          ),
        ),
      );
    });

    test('rejects a missing stable provider subject', () {
      expect(
        () => VerifiedMailboxIdentity.fromValidatedProviderClaims(
          requestedEmail: 'person@example.com',
          provider: 'google',
          subject: ' ',
          providerEmail: 'person@example.com',
          providerEmailVerified: true,
        ),
        throwsA(
          isA<MailboxOwnershipException>().having(
            (error) => error.failure,
            'failure',
            MailboxOwnershipFailure.missingSubject,
          ),
        ),
      );
    });

    test('rejects missing provider and email claims', () {
      expect(
        () => VerifiedMailboxIdentity.fromValidatedProviderClaims(
          requestedEmail: 'person@example.com',
          provider: ' ',
          subject: 'subject-1',
          providerEmail: 'person@example.com',
          providerEmailVerified: true,
        ),
        throwsA(
          isA<MailboxOwnershipException>().having(
            (error) => error.failure,
            'failure',
            MailboxOwnershipFailure.missingProvider,
          ),
        ),
      );

      expect(
        () => VerifiedMailboxIdentity.fromValidatedProviderClaims(
          requestedEmail: 'person@example.com',
          provider: 'google',
          subject: 'subject-1',
          providerEmail: ' ',
          providerEmailVerified: true,
        ),
        throwsA(
          isA<MailboxOwnershipException>().having(
            (error) => error.failure,
            'failure',
            MailboxOwnershipFailure.missingProviderEmail,
          ),
        ),
      );
    });

    test('rejects an empty requested address', () {
      expect(
        () => VerifiedMailboxIdentity.fromValidatedProviderClaims(
          requestedEmail: ' ',
          provider: 'google',
          subject: 'subject-1',
          providerEmail: 'person@example.com',
          providerEmailVerified: true,
        ),
        throwsA(
          isA<MailboxOwnershipException>().having(
            (error) => error.failure,
            'failure',
            MailboxOwnershipFailure.missingRequestedEmail,
          ),
        ),
      );
    });
  });
}
