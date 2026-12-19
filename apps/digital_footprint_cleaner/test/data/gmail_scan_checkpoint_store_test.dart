import 'package:digital_footprint_cleaner/data/gmail_scan_checkpoint_store.dart';
import 'package:digital_footprint_cleaner/data/secure_credential_store.dart';
import 'package:digital_footprint_cleaner/domain/gmail_scan_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

class _Storage implements SecureKeyValueStorage {
  final values = <String, String>{};
  @override
  Future<String?> read({required String key}) async => values[key];
  @override
  Future<void> write({required String key, required String value}) async { values[key] = value; }
  @override
  Future<void> delete({required String key}) async { values.remove(key); }
}

GmailScanResult _result({int days = 7, bool truncated = false}) => GmailScanResult(
  scannedMessageCount: 0, matchedFindings: const [], newFindingsCount: 0,
  truncated: truncated, periodDays: days,
);

void main() {
  test('checkpoints persist per verified mailbox and only advance after complete covered windows', () async {
    final storage = _Storage();
    final store = GmailScanCheckpointStore(storage);
    final first = DateTime.utc(2026, 12, 1, 12);
    final next = first.add(const Duration(days: 3));
    expect(await store.record('A@example.com', first, _result()), first);
    expect(await GmailScanCheckpointStore(storage).read('a@example.com'), first);
    expect(await store.read('other@example.com'), isNull);
    expect(await store.record('a@example.com', next, _result(truncated: true)), first);
    expect(await store.record('a@example.com', next, _result(days: 2)), first);
    expect(await store.record('a@example.com', next, _result(days: 4)), next);
    expect(await store.record('a@example.com', first, _result()), next);
    await store.record('other@example.com', first, _result());
    await store.reset('A@example.com');
    expect(await store.read('a@example.com'), isNull);
    expect(await store.read('other@example.com'), first);
  });

  test('incremental range overlaps, refuses dates outside bounds and supports weekly advice', () {
    final first = DateTime.utc(2026, 12, 1);
    expect(GmailScanCheckpointStore.daysSince(first, first), 1);
    expect(GmailScanCheckpointStore.daysSince(first, first.add(const Duration(days: 2, hours: 2))), 4);
    expect(GmailScanCheckpointStore.daysSince(first, first.add(const Duration(days: 366))), isNull);
    expect(GmailScanCheckpointStore.daysSince(null, first), isNull);
    expect(GmailScanCheckpointStore.reviewDue(first, first.add(const Duration(days: 6))), isFalse);
    expect(GmailScanCheckpointStore.reviewDue(first, first.add(const Duration(days: 7))), isTrue);
  });
}
