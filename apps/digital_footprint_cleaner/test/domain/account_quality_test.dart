import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/account_quality.dart';
import 'package:digital_footprint_cleaner/domain/account_classifier.dart';
import 'package:digital_footprint_cleaner/domain/initial_service_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

AccountFinding finding(String domain, {FindingStatus status = FindingStatus.needsReview,
    List<AccountEvidence> evidence = const [], String category = 'Test'}) =>
    AccountFinding(serviceName: domain, primaryDomain: domain, category: category,
       confidence: 0.9, status: status, evidence: evidence);

void main() {
  test('sender, marketing, link and transactional evidence never imply an account', () {
    for (final item in [
      const AccountEvidence(type: EvidenceType.senderDomain, description: 'sender'),
      const AccountEvidence(type: EvidenceType.linkDomain, description: 'link'),
      const AccountEvidence(type: EvidenceType.messagePattern, description: 'newsletter',
          semanticCategory: MessageSemanticCategory.marketing),
      const AccountEvidence(type: EvidenceType.messagePattern, description: 'order',
          semanticCategory: MessageSemanticCategory.transactional),
    ]) {
      final value = finding('unknown.example', evidence: [item]);
      expect(isProbableAccount(value), isFalse);
      expect(isWeakEvidence(value), isTrue);
      expect(belongsInMainList(value), isFalse);
      expect(canQueueFinding(value), isFalse);
    }
  });

  test('lifecycle evidence is probable, not confirmed; legacy and infrastructure are blocked', () {
    const evidence = [AccountEvidence(type: EvidenceType.messagePattern, description: 'registration',
          semanticCategory: MessageSemanticCategory.accountLifecycle)];
    final value = finding('unknown.example', evidence: evidence);
    expect(isProbableAccount(value), isTrue);
    expect(value.status, FindingStatus.needsReview);
    expect(canQueueFinding(value), isTrue);
    expect(canQueueFinding(finding('unknown.example', evidence: evidence,
        status: FindingStatus.legacyReview)), isFalse);
    expect(canQueueFinding(finding('unknown.example', evidence: evidence,
        status: FindingStatus.dismissed)), isFalse);
    expect(canQueueFinding(finding('unknown.example', evidence: evidence,
        category: 'Infrastruttura email - da verificare')), isFalse);
  });

  test('confirmed accounts can queue; Google identity cannot', () {
    expect(canQueueFinding(finding('unknown.example', status: FindingStatus.confirmed)), isTrue);
    for (final domain in ['google.com', 'accounts.google.com', 'gmail.com',
      'googlemail.com', 'google.it', 'GOOGLE.COM.']) {
      expect(isProtectedAccountDomain(domain), isTrue);
      expect(canQueueFinding(finding(domain, status: FindingStatus.confirmed)), isFalse);
    }
    expect(isProtectedAccountDomain('google.com.example.org'), isFalse);
  });

  test('explicit Experteer aliases group without merging deceptive or unknown hosts', () {
    expect(serviceGroupKey('reply.experteer.it'), 'experteer.it');
    expect(serviceGroupKey('email.experteer.com'), 'experteer.it');
    expect(serviceGroupKey('experteer.com.example.org'), 'experteer.com.example.org');
    expect(serviceGroupKey('mail.unknown.example'), 'mail.unknown.example');
    const classifier = AccountClassifier(catalog: initialServiceCatalog);
    final results = classifier.classify(const [
      AccountEvidence(type: EvidenceType.senderDomain, description: 'a', observedValue: 'reply.experteer.it'),
      AccountEvidence(type: EvidenceType.senderDomain, description: 'b', observedValue: 'email.experteer.com'),
    ]);
    expect(results, hasLength(1));
    expect(results.single.serviceName, 'Experteer');
    expect(results.single.evidence, hasLength(2));
    expect(isProbableAccount(results.single), isFalse);
  });
}
