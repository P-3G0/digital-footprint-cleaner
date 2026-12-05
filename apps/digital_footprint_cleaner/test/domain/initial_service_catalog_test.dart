import 'package:flutter_test/flutter_test.dart';
import 'package:digital_footprint_cleaner/domain/account_classifier.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/initial_service_catalog.dart';

void main() {
  test('seed catalog has unique primary domains', () {
    final domains = initialServiceCatalog
        .map((service) => service.primaryDomain)
        .toList();

    expect(initialServiceCatalog, hasLength(15));
    expect(domains.toSet(), hasLength(domains.length));
  });

  test('catalog classifies a known service sender domain', () {
    const classifier = AccountClassifier(catalog: initialServiceCatalog);

    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Sender domain matched the local catalog',
        observedValue: 'no-reply@spotify.com',
      ),
    ]);

    expect(results, hasLength(1));
    expect(results.single.serviceName, 'Spotify');
    expect(results.single.category, 'Entertainment');
    expect(results.single.status, FindingStatus.needsReview);
  });

  test('catalog matches subdomains but not deceptive suffixes', () {
    const classifier = AccountClassifier(catalog: initialServiceCatalog);

    final trusted = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Known subdomain',
        observedValue: 'mail.dropbox.com',
      ),
    ]);
    final deceptive = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Deceptive suffix',
        observedValue: 'dropbox.com.attacker.invalid',
      ),
    ]);

    expect(trusted.single.serviceName, 'Dropbox');
    expect(deceptive, isEmpty);
  });
}
