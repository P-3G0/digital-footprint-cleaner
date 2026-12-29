import 'package:flutter_test/flutter_test.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_classifier.dart';
import 'package:digital_footprint_cleaner/domain/gmail_scan_coordinator.dart';
import 'package:digital_footprint_cleaner/domain/service_definition.dart';

class FakeGmailSenderMetadataScanner implements GmailSenderMetadataScanner {
  FakeGmailSenderMetadataScanner(this.batch, {this.checkpoints = const [], this.failAfterCheckpoints = false});

  final List<GmailSenderScanBatch> checkpoints;
  final bool failAfterCheckpoints;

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
    for (final checkpoint in checkpoints) {
      onProgress?.call(GmailScanProgress(scannedMessageCount: checkpoint.scannedMessageCount,
        distinctDomainCount: checkpoint.senderDomains.length, checkpoint: checkpoint));
    }
    if (failAfterCheckpoints) throw StateError('Simulated native failure');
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

  test('persists cumulative checkpoints before a failure at 500 messages', () async {
    final repository = InMemoryAccountFindingRepository([]);
    final checkpoints = List.generate(5, (i) => GmailSenderScanBatch(
      scannedMessageCount: (i + 1) * 100,
      senderDomains: List.generate(i + 1, (j) => GmailSenderDomainAggregate(
        domain: 'service$j.test', messageCount: 1,
      )),
    ));
    final coordinator = GmailScanCoordinator(
      scanner: FakeGmailSenderMetadataScanner(null, checkpoints: checkpoints, failAfterCheckpoints: true),
      classifier: classifier, repository: repository,
    );
    final committed = <int>[];
    await expectLater(coordinator.scan(verifiedEmail: 'owner@example.test',
      onProgress: (progress) {
        if (progress.checkpointSaved) committed.add(progress.savedFindingCount!);
      }), throwsStateError);
    expect(committed, [1, 2, 3, 4, 5]);
    expect(await repository.getAll(), hasLength(5));
  });

  test('final cumulative scan does not double-count checkpoint findings', () async {
    const first = GmailSenderScanBatch(scannedMessageCount: 100,
      senderDomains: [GmailSenderDomainAggregate(domain: 'example.test', messageCount: 100)]);
    const last = GmailSenderScanBatch(scannedMessageCount: 500,
      senderDomains: [GmailSenderDomainAggregate(domain: 'example.test', messageCount: 499),
        GmailSenderDomainAggregate(domain: 'other.test', messageCount: 1)]);
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(scanner: FakeGmailSenderMetadataScanner(last, checkpoints: [first, last]),
      classifier: classifier, repository: repository);
    final result = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
    expect(result.newFindingsCount, 2);
    expect(await repository.getAll(), hasLength(2));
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
    scanner.batch = const GmailSenderScanBatch(
      scannedMessageCount: 1,
      senderDomains: [],
      linkDomains: [
        GmailLinkDomainAggregate(domain: 'example.test', messageCount: 1),
      ],
    );
    final second = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
    final third = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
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


  test('persists a partial interrupted batch and reports final processing stages', () async {
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: FakeGmailSenderMetadataScanner(const GmailSenderScanBatch(
        scannedMessageCount: 400,
        senderDomains: [GmailSenderDomainAggregate(domain: 'example.test', messageCount: 1)],
        truncated: true,
        interrupted: true,
      )),
      classifier: classifier,
      repository: repository,
    );
    final phases = <GmailScanPhase>[];
    final result = (await coordinator.scan(
      verifiedEmail: 'owner@example.test',
      onProgress: (progress) => phases.add(progress.phase),
    ))!;
    expect(result.scannedMessageCount, 400);
    expect(result.interrupted, isTrue);
    expect(result.truncated, isTrue);
    expect(await repository.getAll(), hasLength(1));
    expect(phases, [GmailScanPhase.classifying, GmailScanPhase.saving]);
  });
}
