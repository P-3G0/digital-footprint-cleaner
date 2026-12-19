import 'package:flutter_test/flutter_test.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_classifier.dart';
import 'package:digital_footprint_cleaner/domain/gmail_scan_coordinator.dart';
import 'package:digital_footprint_cleaner/domain/service_definition.dart';

class FakeGmailSenderMetadataScanner implements GmailSenderMetadataScanner {
  FakeGmailSenderMetadataScanner(this.batch);

  GmailSenderScanBatch? batch;
  String? receivedEmail;
  int? receivedMaxMessages;
  int? receivedLookbackDays;

  @override
  Future<GmailSenderScanBatch?> scanSenderDomains({
    required String expectedEmail,
    required int maxMessages,
    required int lookbackDays,
    GmailScanProgressCallback? onProgress,
  }) async {
    receivedEmail = expectedEmail;
    receivedMaxMessages = maxMessages;
    receivedLookbackDays = lookbackDays;
    return batch;
  }
}

void main() {
  const service = ServiceDefinition(
    name: 'Example',
    primaryDomain: 'example.test',
    category: 'Utilities',
    domains: ['example.test'],
  );
  const classifier = AccountClassifier(catalog: [service]);

  test('supports a smaller diagnostic sample and enforces the requested cap', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(scannedMessageCount: 0, senderDomains: [], truncated: true),
    );
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: InMemoryAccountFindingRepository([]),
    );
    final result = (await coordinator.scan(verifiedEmail: 'owner@example.test', maxMessages: 25))!;
    expect(scanner.receivedMaxMessages, 25);
    expect(result.messageLimit, 25);
    expect(result.truncated, isTrue);
    await expectLater(
      coordinator.scan(verifiedEmail: 'owner@example.test', maxMessages: 501),
      throwsArgumentError,
    );
    scanner.batch = const GmailSenderScanBatch(scannedMessageCount: 26, senderDomains: []);
    await expectLater(
      coordinator.scan(verifiedEmail: 'owner@example.test', maxMessages: 25),
      throwsStateError,
    );
  });

  test('passes an explicitly selected recent period to the platform scanner', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(scannedMessageCount: 0, senderDomains: []),
    );
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: InMemoryAccountFindingRepository([]),
    );
    final result = (await coordinator.scan(verifiedEmail: 'owner@example.test', periodDays: 7))!;
    expect(scanner.receivedLookbackDays, 7);
    expect(result.periodDays, 7);
    await expectLater(coordinator.scan(verifiedEmail: 'owner@example.test', periodDays: 0),
        throwsArgumentError);
    await expectLater(coordinator.scan(verifiedEmail: 'owner@example.test', periodDays: 366),
        throwsArgumentError);
  });

  test('a previously kept alias is not reintroduced as a new canonical account', () async {
    final repository = InMemoryAccountFindingRepository([
      AccountFinding(serviceName: 'mail.example.test', primaryDomain: 'mail.example.test',
        category: 'Dominio/servizio - da verificare', confidence: 0.15,
        evidence: const [], status: FindingStatus.kept),
    ]);
    final scanner = FakeGmailSenderMetadataScanner(const GmailSenderScanBatch(
      scannedMessageCount: 1,
      senderDomains: [GmailSenderDomainAggregate(domain: 'example.test', messageCount: 1)],
    ));
    final coordinator = GmailScanCoordinator(scanner: scanner, classifier: classifier, repository: repository);
    final result = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
    expect(result.newFindingsCount, 0);
    expect(result.decisionFindings, isEmpty);
    expect((await repository.getAll()).single.primaryDomain, 'mail.example.test');
    expect((await repository.getAll()).single.status, FindingStatus.kept);
    expect((await repository.getAll()).single.evidence, isNotEmpty);
  });

  test('requests bounded metadata and preserves both catalog and unknown domains', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      GmailSenderScanBatch(
        scannedMessageCount: 3,
        senderDomains: [
          GmailSenderDomainAggregate(
            domain: 'mail.example.test',
            messageCount: 2,
            latestMessageAt: DateTime.utc(2026, 12, 1),
          ),
          const GmailSenderDomainAggregate(
            domain: 'unrelated.invalid',
            messageCount: 1,
          ),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    final result = (await coordinator.scan(
      verifiedEmail: '  owner@example.test  ',
    ))!;

    expect(scanner.receivedEmail, 'owner@example.test');
    expect(scanner.receivedMaxMessages, 500);
    expect(scanner.receivedLookbackDays, 365);
    expect(result.scannedMessageCount, 3);
    expect(result.matchedFindings, hasLength(2));
    expect(result.newFindingsCount, 2);
    expect(result.recognizedServiceCount, 1);
    expect(result.unclassifiedDomainCount, 1);
    final recognized = result.matchedFindings.firstWhere(
      (finding) => finding.primaryDomain == 'example.test',
    );
    expect(recognized.evidence.single.observedValue, 'mail.example.test');
    expect(recognized.evidence.single.description, contains('2 messaggi'));
    final unknown = result.matchedFindings.firstWhere(
      (finding) => finding.primaryDomain == 'unrelated.invalid',
    );
    expect(unknown.category, 'Dominio/servizio - da verificare');
    expect(unknown.confidence, 0.15);
    expect(await repository.getAll(), hasLength(2));
  });


  test('recognizes a service from message links even when sender is infrastructure', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 2,
        senderDomains: [
          GmailSenderDomainAggregate(
            domain: 'sendgrid.net',
            messageCount: 2,
          ),
        ],
        linkDomains: [
          GmailLinkDomainAggregate(
            domain: 'example.test',
            messageCount: 1,
          ),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    final result = (await coordinator.scan(
      verifiedEmail: 'owner@example.test',
    ))!;

    expect(result.matchedFindings, hasLength(2));
    final service = result.matchedFindings.firstWhere(
      (finding) => finding.primaryDomain == 'example.test',
    );
    expect(service.evidence.single.type, EvidenceType.linkDomain);
    expect(service.evidence.single.description, contains('link'));
    final infrastructure = result.matchedFindings.firstWhere(
      (finding) => finding.primaryDomain == 'sendgrid.net',
    );
    expect(infrastructure.category, 'Infrastruttura email - da verificare');
    expect(result.recognizedServiceCount, 1);
  });

  test('merges sender and link evidence for the same unclassified domain', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 2,
        senderDomains: [
          GmailSenderDomainAggregate(domain: 'unknown.test', messageCount: 1),
        ],
        linkDomains: [
          GmailLinkDomainAggregate(domain: 'unknown.test', messageCount: 1),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    final result = (await coordinator.scan(
      verifiedEmail: 'owner@example.test',
    ))!;

    final unknown = result.matchedFindings.single;
    expect(unknown.primaryDomain, 'unknown.test');
    expect(unknown.evidence, hasLength(2));
    expect(result.unclassifiedDomainCount, 1);
  });

  test('labels known email delivery infrastructure separately from accounts', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 2,
        senderDomains: [
          GmailSenderDomainAggregate(
            domain: 'sendgrid.net',
            messageCount: 2,
          ),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    final result = (await coordinator.scan(
      verifiedEmail: 'owner@example.test',
    ))!;

    expect(result.matchedFindings, hasLength(1));
    expect(result.matchedFindings.single.category,
        'Infrastruttura email - da verificare');
    expect(result.matchedFindings.single.confidence, 0.05);
    expect(result.recognizedServiceCount, 0);
    expect(result.unclassifiedDomainCount, 1);
    expect(await repository.getAll(), hasLength(1));
  });

  test('repeated scans merge new evidence without duplicating a service', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 1,
        senderDomains: [
          GmailSenderDomainAggregate(domain: 'example.test', messageCount: 1),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    final first = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
    expect(first.decisionFindings, hasLength(1));
    await repository.updateStatus((await repository.getAll()).single, FindingStatus.kept);
    scanner.batch = const GmailSenderScanBatch(
      scannedMessageCount: 1,
      senderDomains: [],
      linkDomains: [
        GmailLinkDomainAggregate(domain: 'example.test', messageCount: 1),
      ],
    );
    final second = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
    expect(second.matchedFindings.single.status, FindingStatus.kept);
    expect(second.decisionFindings, isEmpty);
    await repository.updateStatus((await repository.getAll()).single, FindingStatus.removalPending);
    final third = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
    expect(third.matchedFindings.single.status, FindingStatus.removalPending);
    expect(third.decisionFindings, isEmpty);
    final stored = await repository.getAll();

    expect(first.newFindingsCount, 1);
    expect(second.newFindingsCount, 0);
    expect(third.newFindingsCount, 0);
    expect(stored, hasLength(1));
    expect(stored.single.evidence.map((item) => item.type).toSet(),
        {EvidenceType.senderDomain, EvidenceType.linkDomain});
    expect(second.matchedFindings.single.evidence, hasLength(2));
    expect(third.matchedFindings.single.evidence, hasLength(2));
  });

  test('consent cancellation does not persist findings', () async {
    final scanner = FakeGmailSenderMetadataScanner(null);
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );
    final result = await coordinator.scan(verifiedEmail: 'owner@example.test');
    expect(result, isNull);
    expect(await repository.getAll(), isEmpty);
  });

  test('rejects invalid mailbox before contacting the scanner', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(scannedMessageCount: 0, senderDomains: []),
    );
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: InMemoryAccountFindingRepository([]),
    );

    await expectLater(
      coordinator.scan(verifiedEmail: 'not-an-email'),
      throwsArgumentError,
    );
    expect(scanner.receivedEmail, isNull);
  });

  test('rejects invalid scanner aggregates instead of persisting them', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 1,
        senderDomains: [
          GmailSenderDomainAggregate(
            domain: 'example.test.attacker.invalid',
            messageCount: 2,
          ),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    await expectLater(
      coordinator.scan(verifiedEmail: 'owner@example.test'),
      throwsStateError,
    );
    expect(await repository.getAll(), isEmpty);
  });

  test('propagates the bounded result flag without exposing message content', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 500,
        senderDomains: [],
        truncated: true,
      ),
    );
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: InMemoryAccountFindingRepository([]),
    );

    final result = await coordinator.scan(verifiedEmail: 'owner@example.test');

    expect(result, isNotNull);
    final completedResult = result!;
    expect(completedResult.truncated, isTrue);
    expect(completedResult.matchedFindings, isEmpty);
  });
  test('promotes an explicit account lifecycle message above a plain link signal', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 1,
        senderDomains: [],
        linkDomains: [
          GmailLinkDomainAggregate(
            domain: 'example.test',
            messageCount: 1,
          ),
        ],
        semanticSignals: [
          GmailSemanticSignalAggregate(
            domain: 'example.test',
            category: MessageSemanticCategory.accountLifecycle,
            messageCount: 1,
          ),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    final result = (await coordinator.scan(
      verifiedEmail: 'owner@example.test',
    ))!;

    expect(result.matchedFindings, hasLength(1));
    expect(result.matchedFindings.single.primaryDomain, 'example.test');
    expect(result.matchedFindings.single.confidence, closeTo(0.5875, 0.000001));
    expect(
      result.matchedFindings.single.evidence.any(
        (item) => item.semanticCategory == MessageSemanticCategory.accountLifecycle,
      ),
      isTrue,
    );
  });

  test('does not create an unknown service from a newsletter-only link domain', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 1,
        senderDomains: [],
        linkDomains: [
          GmailLinkDomainAggregate(
            domain: 'newsletter-link.invalid',
            messageCount: 1,
          ),
        ],
        semanticSignals: [
          GmailSemanticSignalAggregate(
            domain: 'newsletter-link.invalid',
            category: MessageSemanticCategory.marketing,
            messageCount: 1,
          ),
        ],
      ),
    );
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: scanner,
      classifier: classifier,
      repository: repository,
    );

    final result = (await coordinator.scan(
      verifiedEmail: 'owner@example.test',
    ))!;

    expect(result.matchedFindings, isEmpty);
    expect(await repository.getAll(), isEmpty);
  });

}
