import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/presentation/service_presentation.dart';
import 'package:flutter_test/flutter_test.dart';

AccountFinding finding(String domain, {String? name, String category = 'Dominio/servizio - da verificare'}) =>
    AccountFinding(serviceName: name ?? domain, primaryDomain: domain,
        category: category, confidence: 0.15, evidence: []);

void main() {
  test('catalog identifies main brand from a valid subdomain', () {
    final service = ServicePresentation.of(finding('mail.spotify.com'));
    expect(service.name, 'Spotify');
    expect(service.category, 'Intrattenimento');
  });
  test('lookalike and unknown domains are not presented as known brands', () {
    final service = ServicePresentation.of(finding('spotify.com.example.org'));
    expect(service.name, 'spotify.com.example.org');
    expect(service.category, 'Servizio non identificato');
  });
  test('mail infrastructure is not presented as the main account', () {
    final service = ServicePresentation.of(finding('sendgrid.net',
        category: 'Infrastruttura email - da verificare'));
    expect(service.isInfrastructure, isTrue);
    expect(service.summary, contains('Non è automaticamente'));
  });
  test('deletion draft rejects headers and multiple recipients', () {
    expect(isSingleDeletionContact('privacy@example.org'), isTrue);
    for (final bad in ['', 'a@example.org,b@example.org',
      'a@example.org?bcc=b@example.org', 'a@example.org\nb@example.org',
      'a@example.org; b@example.org', 'mailto:a@example.org']) {
      expect(isSingleDeletionContact(bad), isFalse, reason: bad);
    }
  });
}
