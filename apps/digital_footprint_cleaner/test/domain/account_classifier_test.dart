import 'package:flutter_test/flutter_test.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/account_classifier.dart';
import 'package:digital_footprint_cleaner/domain/service_definition.dart';

void main() {
  const service = ServiceDefinition(
    name: 'Example',
    primaryDomain: 'example.test',
    category: 'Utilities',
    domains: ['example.test'],
  );
  const classifier = AccountClassifier(catalog: [service]);

  test('matches exact sender domain and records evidence', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Sender domain match',
        observedValue: 'mail.example.test',
      ),
    ]);

    expect(results, hasLength(1));
    expect(results.single.serviceName, 'Example');
    expect(results.single.confidence, 0.75);
    expect(results.single.evidence, hasLength(1));
  });

  test('matches URL host and combines independent evidence types', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Sender domain match',
        observedValue: 'example.test',
      ),
      AccountEvidence(
        type: EvidenceType.linkDomain,
        description: 'Link host match',
        observedValue: 'https://www.example.test/account',
      ),
    ]);

    expect(results, hasLength(1));
    expect(results.single.confidence, closeTo(0.9125, 0.000001));
    expect(results.single.evidence, hasLength(2));
  });

  test('does not match lookalike or unrelated domains', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Lookalike domain',
        observedValue: 'example.test.attacker.invalid',
      ),
      AccountEvidence(
        type: EvidenceType.linkDomain,
        description: 'Unrelated domain',
        observedValue: 'other.test',
      ),
    ]);

    expect(results, isEmpty);
  });

  test('ignores evidence without a domain value', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.messagePattern,
        description: 'Message wording matched',
      ),
    ]);

    expect(results, isEmpty);
  });

  test('repeated sender evidence does not inflate confidence', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Sender 1',
        observedValue: 'example.test',
      ),
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Sender 2',
        observedValue: 'mail.example.test',
      ),
    ]);

    expect(results.single.confidence, 0.75);
  });
}
