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
    expect(results.single.confidence, 0.35);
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
    expect(results.single.confidence, closeTo(0.5125, 0.000001));
    expect(results.single.evidence, hasLength(2));
  });

  test('normalizes URL hosts with ports and query strings', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.linkDomain,
        description: 'Link host with port and query',
        observedValue: 'https://www.example.test:8443/account?source=email',
      ),
    ]);

    expect(results, hasLength(1));
    expect(results.single.primaryDomain, 'example.test');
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

  test('rejects malformed domain labels and ports', () {
    final malformedDomains = [
      '.example.test',
      'example..test',
      '-example.test',
      'example-.test',
      'example.test.',
      'example.test:abc',
      'example.test:70000',
      'example.test:0',
      'example.test@attacker.invalid',
    ];

    final results = classifier.classify([
      for (final domain in malformedDomains)
        AccountEvidence(
          type: EvidenceType.senderDomain,
          description: 'Malformed domain',
          observedValue: domain,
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

    expect(results.single.confidence, 0.35);
  });
  test('lifecycle evidence increases confidence beyond sender and link domains', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Sender domain',
        observedValue: 'example.test',
      ),
      AccountEvidence(
        type: EvidenceType.linkDomain,
        description: 'Link domain',
        observedValue: 'example.test',
      ),
      AccountEvidence(
        type: EvidenceType.messagePattern,
        description: 'Account verification message',
        observedValue: 'example.test',
        semanticCategory: MessageSemanticCategory.accountLifecycle,
      ),
    ]);

    expect(results, hasLength(1));
    expect(results.single.confidence, closeTo(0.731875, 0.000001));
    expect(results.single.evidence, hasLength(3));
  });

  test('marketing-only link evidence does not create an account finding', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.linkDomain,
        description: 'Newsletter link',
        observedValue: 'example.test',
      ),
      AccountEvidence(
        type: EvidenceType.messagePattern,
        description: 'Newsletter and unsubscribe footer',
        observedValue: 'example.test',
        semanticCategory: MessageSemanticCategory.marketing,
      ),
    ]);

    expect(results, isEmpty);
  });

  test('transactional messages add weaker evidence than account lifecycle', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.linkDomain,
        description: 'Order link',
        observedValue: 'example.test',
      ),
      AccountEvidence(
        type: EvidenceType.messagePattern,
        description: 'Invoice and payment receipt',
        observedValue: 'example.test',
        semanticCategory: MessageSemanticCategory.transactional,
      ),
    ]);

    expect(results, hasLength(1));
    expect(results.single.confidence, closeTo(0.3625, 0.000001));
  });

  test('ignores untyped message-pattern evidence even when a domain is present', () {
    final results = classifier.classify(const [
      AccountEvidence(
        type: EvidenceType.messagePattern,
        description: 'Unspecified message pattern',
        observedValue: 'example.test',
      ),
    ]);

    expect(results, isEmpty);
  });

}
