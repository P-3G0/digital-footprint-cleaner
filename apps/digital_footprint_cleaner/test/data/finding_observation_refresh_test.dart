import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _verifyRefresh(AccountFindingRepository repo) async {
  final old = DateTime.utc(2025, 2, 1);
  final recent = DateTime.utc(2026, 12, 12);
  AccountEvidence signal(DateTime at) => AccountEvidence(
      type: EvidenceType.messagePattern, description: 'Registration signal',
      observedValue: 'example.com', semanticCategory: MessageSemanticCategory.accountLifecycle,
      observedAt: at);
  await repo.add(AccountFinding(serviceName: 'Example', primaryDomain: 'example.com',
      category: 'Software', confidence: 0.5, evidence: [signal(old)]));
  final finding = (await repo.getAll()).single;
  await repo.updateStatus(finding, FindingStatus.kept);
  await repo.mergeEvidence(finding, evidence: [signal(recent), signal(old)], confidence: 0.8);
  await repo.mergeEvidence(finding, evidence: [signal(old)], confidence: 0.5);
  final refreshed = (await repo.getAll()).single;
  expect(refreshed.evidence, hasLength(1));
  expect(refreshed.evidence.single.observedAt?.millisecondsSinceEpoch, recent.millisecondsSinceEpoch);
  expect(refreshed.status, FindingStatus.kept);
  expect(refreshed.confidence, 0.8);
}

void main() {
  test('in-memory updates most recent observation without changing keep decision', () async {
    await _verifyRefresh(InMemoryAccountFindingRepository([]));
  });
  test('SQLite updates most recent observation without changing keep decision', () async {
    final database = AppDatabase(NativeDatabase.memory());
    try {
      await _verifyRefresh(DriftAccountFindingRepository(database));
    } finally {
      await database.close();
    }
  });
}
