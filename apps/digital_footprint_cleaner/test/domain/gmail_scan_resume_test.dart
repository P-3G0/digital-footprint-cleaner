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


class ScriptedResumableScanner implements ResumableGmailScanner {
  ScriptedResumableScanner(this.results, {this.onCall});
  final List<GmailSenderScanBatch?> results;
  final void Function(int call)? onCall;
  final receivedTokens = <String?>[];
  final receivedCutoffs = <int?>[];

  @override
  Future<GmailSenderScanBatch?> scanSenderDomains({
    required String expectedEmail, required int maxMessages, required int lookbackDays,
    GmailScanProgressCallback? onProgress, int? beforeEpochSeconds, String? resumePageToken,
  }) async {
    receivedTokens.add(resumePageToken);
    receivedCutoffs.add(beforeEpochSeconds);
    final index = receivedTokens.length - 1;
    if (index >= results.length) throw StateError('Unexpected repeated scan');
    onCall?.call(index);
    final result = results[index];
    if (result != null) {
      onProgress?.call(GmailScanProgress(scannedMessageCount: result.scannedMessageCount,
        distinctDomainCount: result.senderDomains.length, estimatedMessageCount: 500));
    }
    return result;
  }
}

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

  test('continuous scan processes 1200 messages with no repeated consent action', () async {
    final store = FakePositionStore();
    final repository = InMemoryAccountFindingRepository([]);
    final scanner = ScriptedResumableScanner([
      batch(500, 'first.example', token: 'page-2'),
      batch(500, 'second.example', token: 'page-3'),
      batch(200, 'third.example'),
    ]);
    final coordinator = GmailScanCoordinator(scanner: scanner, classifier: classifier,
      repository: repository, positionStore: store);
    final progress = <GmailScanProgress>[];
    final result = (await coordinator.scanAll(verifiedEmail: email, control: GmailScanRunControl(),
      interLotDelay: Duration.zero, onProgress: progress.add))!;
    expect(result.scannedMessageCount, 1200);
    expect(result.newFindingsCount, 3);
    expect(result.completedLots, 3);
    expect(result.truncated, isFalse);
    expect(result.paused, isFalse);
    expect(scanner.receivedTokens, [null, 'page-2', 'page-3']);
    expect(scanner.receivedCutoffs.toSet(), hasLength(1));
    expect(progress.map((p) => p.lotNumber).toSet(), {1, 2, 3});
    expect(progress.every((p) => p.estimatedMessageCount == null), isTrue);
    expect(await repository.getAll(), hasLength(3));
    expect(store.values, isEmpty);
  });

  test('pause at a completed page persists the cursor and later resumes without restarting', () async {
    final store = FakePositionStore();
    final repository = InMemoryAccountFindingRepository([]);
    final control = GmailScanRunControl();
    final scanner = ScriptedResumableScanner([
      batch(100, 'first.example', token: 'after-page'),
    ], onCall: (_) => control.requestPause());
    final coordinator = GmailScanCoordinator(scanner: scanner, classifier: classifier,
      repository: repository, positionStore: store);
    final paused = (await coordinator.scanAll(verifiedEmail: email, control: control,
      interLotDelay: Duration.zero))!;
    expect(paused.paused, isTrue);
    expect(paused.scannedMessageCount, 100);
    expect(scanner.receivedTokens, [null]);
    expect(store.values[email]!.processed, 100);
    final next = ScriptedResumableScanner([batch(500, 'second.example', token: 'final-page'),
      batch(50, 'third.example')]);
    final resumed = (await GmailScanCoordinator(scanner: next, classifier: classifier,
      repository: repository, positionStore: store).scanAll(verifiedEmail: email,
      control: GmailScanRunControl(), interLotDelay: Duration.zero))!;
    expect(next.receivedTokens, ['after-page', 'final-page']);
    expect(resumed.scannedMessageCount, 650);
    expect(await repository.getAll(), hasLength(3));
  });

  test('interrupted lot stops automatic continuation without advancing past committed page', () async {
    final store = FakePositionStore();
    final scanner = ScriptedResumableScanner([
      batch(500, 'first.example', token: 'next-page'),
      batch(50, 'partial.example', interrupted: true),
    ]);
    final result = (await GmailScanCoordinator(scanner: scanner, classifier: classifier,
      repository: InMemoryAccountFindingRepository([]), positionStore: store)
      .scanAll(verifiedEmail: email, control: GmailScanRunControl(), interLotDelay: Duration.zero))!;
    expect(result.interrupted, isTrue);
    expect(result.scannedMessageCount, 550);
    expect(store.values[email]!.processed, 500);
    expect(scanner.receivedTokens, [null, 'next-page']);
  });

  test('cancelled later consent keeps the previous results and position', () async {
    final store = FakePositionStore();
    final scanner = ScriptedResumableScanner([batch(500, 'first.example', token: 'next-page'), null]);
    final result = (await GmailScanCoordinator(scanner: scanner, classifier: classifier,
      repository: InMemoryAccountFindingRepository([]), positionStore: store)
      .scanAll(verifiedEmail: email, control: GmailScanRunControl(), interLotDelay: Duration.zero))!;
    expect(result.authorizationCancelled, isTrue);
    expect(result.truncated, isTrue);
    expect(result.scannedMessageCount, 500);
    expect(result.completedLots, 1);
    expect(store.values[email]!.nextPageToken, 'next-page');
  });

  test('does not spin if the continuation has no message progress', () async {
    final store = FakePositionStore();
    final scanner = ScriptedResumableScanner([const GmailSenderScanBatch(
      scannedMessageCount: 0, senderDomains: [], truncated: true,
      pageBoundary: true, nextPageToken: 'empty-page')]);
    final coordinator = GmailScanCoordinator(scanner: scanner, classifier: classifier,
      repository: InMemoryAccountFindingRepository([]), positionStore: store);
    await expectLater(coordinator.scanAll(verifiedEmail: email, control: GmailScanRunControl(),
      interLotDelay: Duration.zero), throwsStateError);
    expect(scanner.receivedTokens, [null]);
  });

  test('pause during inter-lot delay does not start another Gmail request', () async {
    final control = GmailScanRunControl();
    final scanner = ScriptedResumableScanner([batch(500, 'first.example', token: 'next-page')]);
    final coordinator = GmailScanCoordinator(scanner: scanner, classifier: classifier,
      repository: InMemoryAccountFindingRepository([]), positionStore: FakePositionStore());
    final future = coordinator.scanAll(verifiedEmail: email, control: control,
      interLotDelay: const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    control.requestPause();
    final result = (await future)!;
    expect(result.paused, isTrue);
    expect(scanner.receivedTokens, [null]);
  });

}
