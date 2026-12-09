import 'package:flutter_test/flutter_test.dart';
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_classifier.dart';
import 'package:digital_footprint_cleaner/domain/gmail_scan_coordinator.dart';
import 'package:digital_footprint_cleaner/domain/service_definition.dart';

class FakeGmailSenderMetadataScanner implements GmailSenderMetadataScanner {
  FakeGmailSenderMetadataScanner(this.batch);

  final GmailSenderScanBatch? batch;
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

  test('requests bounded metadata and persists only classified domain evidence', () async {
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
    expect(result.matchedFindings, hasLength(1));
    expect(result.newFindingsCount, 1);
    expect(result.matchedFindings.single.primaryDomain, 'example.test');
    expect(result.matchedFindings.single.evidence.single.observedValue,
        'mail.example.test');
    expect(result.matchedFindings.single.evidence.single.description,
        contains('2 messaggi'));
    expect(await repository.getAll(), hasLength(1));
  });

  test('repeated scans do not create duplicate service findings', () async {
    final scanner = FakeGmailSenderMetadataScanner(
      const GmailSenderScanBatch(
        scannedMessageCount: 1,
        senderDomains: [
          GmailSenderDomainAggregate(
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

    final first = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;
    final second = (await coordinator.scan(verifiedEmail: 'owner@example.test'))!;

    expect(first.newFindingsCount, 1);
    expect(second.newFindingsCount, 0);
    expect(await repository.getAll(), hasLength(1));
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
}
