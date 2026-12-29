import 'package:digital_footprint_cleaner/domain/gmail_scan_coordinator.dart';
import 'package:digital_footprint_cleaner/domain/account_classifier.dart';
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePositionStore implements GmailScanPositionStore {
  final values = <String, GmailScanPosition>{};
  bool failWrites = false;
  @override
  Future<GmailScanPosition?> read(String email) async => values[email];
  @override
  Future<void> write(String email, GmailScanPosition position) async {
    if (failWrites) throw StateError('storage failure');
    values[email] = position;
  }
  @override
  Future<void> clear(String email) async { values.remove(email); }
}

class FakeResumableScanner implements ResumableGmailScanner {
  FakeResumableScanner(this.batch, {this.checkpoints = const []});
  final GmailSenderScanBatch batch;
  final List<GmailSenderScanBatch> checkpoints;
  int? before;
  String? token;
  @override
  Future<GmailSenderScanBatch?> scanSenderDomains({
    required String expectedEmail, required int maxMessages, required int lookbackDays,
    GmailScanProgressCallback? onProgress, int? beforeEpochSeconds, String? resumePageToken,
  }) async {
    before = beforeEpochSeconds;
    token = resumePageToken;
    for (final item in checkpoints) {
      onProgress?.call(GmailScanProgress(scannedMessageCount: item.scannedMessageCount,
          distinctDomainCount: item.senderDomains.length, checkpoint: item));
    }
    return batch;
  }
}

GmailSenderScanBatch batch(int count, String domain, {String? token, bool interrupted = false}) =>
    GmailSenderScanBatch(scannedMessageCount: count, senderDomains: [
      GmailSenderDomainAggregate(domain: domain, messageCount: 1),
    ], truncated: token != null || interrupted, interrupted: interrupted,
    pageBoundary: !interrupted, nextPageToken: token);

void main() {
  const email = 'owner@example.test';
  const classifier = AccountClassifier(catalog: []);

  test('continues past 500 in a new coordinator without re-reading prior pages', () async {
    final store = FakePositionStore();
    final repository = InMemoryAccountFindingRepository([]);
    final first = FakeResumableScanner(batch(500, 'first.example', token: 'next-page'));
    final a = GmailScanCoordinator(scanner: first, classifier: classifier,
        repository: repository, positionStore: store);
    expect((await a.scan(verifiedEmail: email))!.scannedMessageCount, 500);
    expect(store.values[email]!.processed, 500);
    expect(store.values[email]!.nextPageToken, 'next-page');
    expect(store.values[email]!.beforeEpochSeconds, first.before);
    expect(await repository.getAll(), hasLength(1));

    final second = FakeResumableScanner(batch(200, 'second.example'));
    final b = GmailScanCoordinator(scanner: second, classifier: classifier,
        repository: repository, positionStore: store);
    final result = (await b.scan(verifiedEmail: email))!;
    expect(second.token, 'next-page');
    expect(second.before, first.before);
    expect(result.scannedMessageCount, 700);
    expect(result.newFindingsCount, 1);
    expect(result.truncated, isFalse);
    expect(store.values, isEmpty);
    expect(await repository.getAll(), hasLength(2));
  });

  test('an interrupted partial page does not advance the last saved boundary', () async {
    final store = FakePositionStore();
    final repository = InMemoryAccountFindingRepository([]);
    final scanner = FakeResumableScanner(batch(130, 'partial.example', interrupted: true),
      checkpoints: [batch(100, 'complete.example', token: 'after-100')]);
    final coordinator = GmailScanCoordinator(scanner: scanner, classifier: classifier,
        repository: repository, positionStore: store);
    expect((await coordinator.scan(verifiedEmail: email))!.interrupted, isTrue);
    expect(store.values[email]!.processed, 100);
    expect(store.values[email]!.nextPageToken, 'after-100');
    expect(await repository.getAll(), hasLength(2));
    await coordinator.resetPosition(email);
    expect(store.values, isEmpty);
    expect(await repository.getAll(), hasLength(2));
  });

  test('failed cursor persistence never discards committed findings or advances the cursor', () async {
    final store = FakePositionStore()..failWrites = true;
    final repository = InMemoryAccountFindingRepository([]);
    final coordinator = GmailScanCoordinator(
      scanner: FakeResumableScanner(batch(500, 'saved.example', token: 'next-page')),
      classifier: classifier, repository: repository, positionStore: store,
    );
    await expectLater(coordinator.scan(verifiedEmail: email), throwsStateError);
    expect(store.values, isEmpty);
    expect(await repository.getAll(), hasLength(1));
  });

  test('mailbox isolation: a different verified email does not reuse a cursor', () async {
    final store = FakePositionStore();
    await store.write(email, const GmailScanPosition(beforeEpochSeconds: 100, processed: 100,
      nextPageToken: 'first-mailbox'));
    final scanner = FakeResumableScanner(batch(30, 'another.example'));
    final coordinator = GmailScanCoordinator(scanner: scanner, classifier: classifier,
        repository: InMemoryAccountFindingRepository([]), positionStore: store);
    expect((await coordinator.scan(verifiedEmail: 'other@example.test'))!.scannedMessageCount, 30);
    expect(scanner.token, isNull);
    expect(store.values[email]!.nextPageToken, 'first-mailbox');
  });
}
