import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftAccountFindingRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftAccountFindingRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('uses schema version 1', () {
    expect(database.schemaVersion, 1);
  });

  test('persists a finding and its evidence', () async {
    final finding = AccountFinding(
      serviceName: 'Spotify',
      primaryDomain: 'spotify.com',
      category: 'Streaming',
      confidence: 0.8,
      evidence: const [
        AccountEvidence(
          type: EvidenceType.senderDomain,
          description: 'Mittente corrispondente',
          observedValue: 'spotify.com',
        ),
        AccountEvidence(
          type: EvidenceType.manual,
          description: 'Confermato manualmente',
        ),
      ],
    );

    await repository.add(finding);
    final loaded = await repository.getAll();

    expect(loaded, hasLength(1));
    expect(loaded.single.serviceName, 'Spotify');
    expect(loaded.single.primaryDomain, 'spotify.com');
    expect(loaded.single.confidence, 0.8);
    expect(loaded.single.status, FindingStatus.needsReview);
    expect(loaded.single.evidence, hasLength(2));
    expect(loaded.single.evidence.first.type, EvidenceType.senderDomain);
    expect(loaded.single.evidence.first.observedValue, 'spotify.com');
    expect(loaded.single.evidence.last.type, EvidenceType.manual);
  });

  test('persists status changes', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Dropbox',
        primaryDomain: 'dropbox.com',
        category: 'Cloud storage',
        confidence: 0.9,
        evidence: const [],
      ),
    );

    await repository.updateStatus(0, FindingStatus.confirmed);

    expect(
      (await repository.getAll()).single.status,
      FindingStatus.confirmed,
    );
  });

  test('rejects an invalid finding index', () async {
    await expectLater(
      repository.updateStatus(0, FindingStatus.confirmed),
      throwsRangeError,
    );
  });


  test('rolls back a finding when evidence insertion fails', () async {
    await database.customStatement('''
      CREATE TRIGGER reject_evidence_insert
      BEFORE INSERT ON account_evidence_entries
      BEGIN
        SELECT RAISE(ABORT, 'forced evidence insert failure');
      END;
    ''');

    final finding = AccountFinding(
      serviceName: 'Spotify',
      primaryDomain: 'spotify.com',
      category: 'Streaming',
      confidence: 0.8,
      evidence: const [
        AccountEvidence(
          type: EvidenceType.senderDomain,
          description: 'Mittente corrispondente',
          observedValue: 'spotify.com',
        ),
      ],
    );

    await expectLater(repository.add(finding), throwsA(isA<Exception>()));

    expect(await database.select(database.accountFindings).get(), isEmpty);
    expect(
      await database.select(database.accountEvidenceEntries).get(),
      isEmpty,
    );
  });

  test('cascades evidence deletion with its finding', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Spotify',
        primaryDomain: 'spotify.com',
        category: 'Streaming',
        confidence: 0.8,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.senderDomain,
            description: 'Mittente corrispondente',
          ),
        ],
      ),
    );

    await (database.delete(database.accountFindings)).go();

    expect(await repository.getAll(), isEmpty);
    expect(
      await database.select(database.accountEvidenceEntries).get(),
      isEmpty,
    );
  });
}
