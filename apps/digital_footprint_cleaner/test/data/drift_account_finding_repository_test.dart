import 'dart:io';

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

  test('bulk scan saves 500 findings and preserves review decisions on retry', () async {
    final findings = List.generate(500, (i) => AccountFinding(
      serviceName: 'Service $i', primaryDomain: 'service$i.test',
      category: 'Test', confidence: 0.8,
      evidence: [AccountEvidence(type: EvidenceType.senderDomain, description: 'Test',
        observedValue: 'service$i.test')],
    ));
    expect(await repository.saveScanFindings(findings.take(100).toList()), 100);
    final first = (await repository.getAll()).first;
    await repository.updateStatus(first, FindingStatus.dismissed);
    expect(await repository.saveScanFindings(findings), 400);
    expect(await repository.saveScanFindings(findings), 0);
    final stored = await repository.getAll();
    expect(stored, hasLength(500));
    expect(stored.first.status, FindingStatus.dismissed);
    expect(stored.every((finding) => finding.evidence.length == 1), isTrue);
  });

  for (final version in [2, 4]) {
    test('repairs legacy schema $version without discarding existing accounts', () async {
      final legacy = AppDatabase(NativeDatabase.memory(setup: (raw) {
        raw.execute('''
          CREATE TABLE account_findings (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            service_name TEXT NOT NULL, primary_domain TEXT NOT NULL,
            category TEXT NOT NULL, confidence REAL NOT NULL, status TEXT NOT NULL
          );
          CREATE TABLE account_evidence_entries (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            finding_id INTEGER NOT NULL REFERENCES account_findings(id) ON DELETE CASCADE,
            type TEXT NOT NULL, description TEXT NOT NULL,
            observed_at INTEGER, observed_value TEXT
          );
          INSERT INTO account_findings VALUES (1, 'Legacy', 'legacy.test', 'Test', 0.8, 'dismissed');
          INSERT INTO account_evidence_entries VALUES (1, 1, 'senderDomain', 'Legacy evidence', NULL, 'legacy.test');
        ''');
        raw.execute('PRAGMA user_version = $version');
      }));
      try {
        final repo = DriftAccountFindingRepository(legacy);
        final results = await Future.wait([repo.getAll(), repo.getAll()]);
        expect(results.first.single.primaryDomain, 'legacy.test');
        expect(results.last.single.status, FindingStatus.dismissed);
        expect(results.first.single.evidence.single.description, 'Legacy evidence');
        expect(await repo.saveScanFindings(const []), 0);
        final versionRow = await legacy.customSelect('PRAGMA user_version').getSingle();
        expect(versionRow.read<int>('user_version'), 5);
        final tables = await legacy.customSelect("SELECT name FROM sqlite_master WHERE type = 'table'").get();
        expect(tables.map((row) => row.read<String>('name')), containsAll(['erasure_jobs', 'erasure_events']));
      } finally {
        await legacy.close();
      }
    });
  }

  test('recovers unknown historical status without rewriting the original value or blocking other services', () async {
    await database.customSelect('SELECT 1').get();
    await database.customStatement("INSERT INTO account_findings (id, service_name, primary_domain, category, confidence, status) VALUES (10, 'Legacy', 'legacy.test', 'Test', 0.8, 'unknown_status'), (11, 'Valid', 'valid.test', 'Test', 0.9, 'confirmed'), (12, 'Qualified', 'qualified.test', 'Test', 0.7, 'FindingStatus.dismissed')");
    await database.customStatement("INSERT INTO account_evidence_entries (finding_id, type, description, semantic_category) VALUES (10, 'unknown_evidence', 'Preserve this', 'unknown_semantic')");
    final results = await repository.getAll();
    expect(results, hasLength(3));
    expect(results[0].status, FindingStatus.legacyReview);
    expect(results[1].status, FindingStatus.confirmed);
    expect(results[2].status, FindingStatus.dismissed);
    expect(results[0].evidence.single.type, EvidenceType.legacyUnknown);
    expect(results[0].evidence.single.semanticCategory, MessageSemanticCategory.legacyUnknown);
    final rawStatus = await database.customSelect('SELECT status FROM account_findings WHERE id = 10').getSingle();
    expect(rawStatus.read<String>('status'), 'unknown_status');
    expect(await repository.saveScanFindings(List.generate(173, (i) => AccountFinding(
      serviceName: 'New $i', primaryDomain: 'new$i.test', category: 'Test',
      confidence: 0.7, evidence: const [],
    ))), 173);
    expect(await repository.getAll(), hasLength(176));
    await repository.updateStatus(results[0], FindingStatus.confirmed);
    expect((await repository.getAll()).first.status, FindingStatus.confirmed);
    final newStatus = await database.customSelect('SELECT status FROM account_findings WHERE id = 10').getSingle();
    expect(newStatus.read<String>('status'), 'confirmed');
  });

  test('diagnostics never echo database paths or user data', () {
    final error = LocalDatabaseFailure.from(Exception('no such column: confidential@example.test'), 'read');
    expect(error.code, 'db_read_missing_column');
  });

  test('uses schema version 5', () {
    expect(database.schemaVersion, 5);
  });

  test('getAll returns an immutable empty list when no findings exist', () async {
    final findings = await repository.getAll();

    expect(findings, isEmpty);
    expect(
      () => findings.add(
        AccountFinding(
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [],
        ),
      ),
      throwsUnsupportedError,
    );
  });

  test('persists findings after closing and reopening the database', () async {
    final directory =
        await Directory.systemTemp.createTemp('digital-footprint-cleaner-');
    final file = File('${directory.path}/findings.sqlite');
    final firstDatabase = AppDatabase(NativeDatabase(file));

    try {
      final firstRepository =
          DriftAccountFindingRepository(firstDatabase);
      await firstRepository.add(
        AccountFinding(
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
        ),
      );
      await firstDatabase.close();

      final reopenedDatabase = AppDatabase(NativeDatabase(file));
      try {
        final findings =
            await DriftAccountFindingRepository(reopenedDatabase).getAll();

        expect(findings, hasLength(1));
        expect(findings.single.serviceName, 'Spotify');
        expect(findings.single.evidence, hasLength(1));
        expect(
          findings.single.evidence.single.observedValue,
          'spotify.com',
        );
      } finally {
        await reopenedDatabase.close();
      }
    } finally {
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
    }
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

  test('loads evidence for multiple findings without mixing records', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Spotify',
        primaryDomain: 'spotify.com',
        category: 'Streaming',
        confidence: 0.8,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.senderDomain,
            description: 'Spotify sender',
            observedValue: 'spotify.com',
          ),
          AccountEvidence(
            type: EvidenceType.manual,
            description: 'Spotify manual evidence',
          ),
        ],
      ),
    );
    await repository.add(
      AccountFinding(
        serviceName: 'Dropbox',
        primaryDomain: 'dropbox.com',
        category: 'Cloud storage',
        confidence: 0.9,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.linkDomain,
            description: 'Dropbox link',
            observedValue: 'dropbox.com',
          ),
        ],
      ),
    );

    final loaded = await repository.getAll();

    expect(loaded.map((finding) => finding.serviceName),
        ['Spotify', 'Dropbox']);
    expect(loaded[0].evidence, hasLength(2));
    expect(loaded[0].evidence[0].observedValue, 'spotify.com');
    expect(loaded[0].evidence[1].description, 'Spotify manual evidence');
    expect(loaded[1].evidence, hasLength(1));
    expect(loaded[1].evidence.single.observedValue, 'dropbox.com');
  });

  test('database rejects confidence outside the allowed range', () async {
    for (final confidence in [-0.01, 1.01]) {
      await expectLater(
        database.customStatement('''
          INSERT INTO account_findings
            (service_name, primary_domain, category, confidence, status)
          VALUES
            ('Invalid', 'invalid.example', 'Test', $confidence, 'needsReview')
        '''),
        throwsA(isA<Exception>()),
      );
    }

    await repository.add(
      AccountFinding(
        serviceName: 'Valid',
        primaryDomain: 'valid.example',
        category: 'Test',
        confidence: 0.5,
        evidence: const [],
      ),
    );

    await expectLater(
      database.customStatement(
        'UPDATE account_findings SET confidence = 1.01 WHERE id = 1',
      ),
      throwsA(isA<Exception>()),
    );

    expect((await database.select(database.accountFindings).get()).single.confidence,
        0.5);
  });

  test('database rejects infinite confidence values', () async {
    for (final confidence in ['1e999', '-1e999']) {
      await expectLater(
        database.customStatement('''
          INSERT INTO account_findings
            (service_name, primary_domain, category, confidence, status)
          VALUES
            ('Infinite', 'infinite.example', 'Test', $confidence, 'needsReview')
        '''),
        throwsA(isA<Exception>()),
      );
    }
    expect(await database.select(database.accountFindings).get(), isEmpty);
  });

  test('database accepts confidence boundary values', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Zero',
        primaryDomain: 'zero.example',
        category: 'Test',
        confidence: 0,
        evidence: const [],
      ),
    );
    await repository.add(
      AccountFinding(
        serviceName: 'One',
        primaryDomain: 'one.example',
        category: 'Test',
        confidence: 1,
        evidence: const [],
      ),
    );

    expect(
      (await repository.getAll()).map((finding) => finding.confidence),
      [0, 1],
    );
  });

  test('getAll returns immutable evidence collections', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Spotify',
        primaryDomain: 'spotify.com',
        category: 'Streaming',
        confidence: 0.8,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.senderDomain,
            description: 'Sender evidence',
            observedValue: 'spotify.com',
          ),
        ],
      ),
    );

    final findings = await repository.getAll();

    expect(
      () => findings.single.evidence.add(
        const AccountEvidence(
          type: EvidenceType.manual,
          description: 'Should not be appended',
        ),
      ),
      throwsUnsupportedError,
    );
    expect(findings.single.evidence, hasLength(1));
    expect(
      () => findings[0] = findings.single,
      throwsUnsupportedError,
    );
  });

  test('rejects adding a finding that already has a persisted identity', () async {
    await expectLater(
      repository.add(
        AccountFinding(
          id: 7,
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [],
        ),
      ),
      throwsStateError,
    );

    expect(await repository.getAll(), isEmpty);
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

    final finding = (await repository.getAll()).single;
    expect(finding.id, isNotNull);
    await repository.updateStatus(finding, FindingStatus.confirmed);

    expect(
      (await repository.getAll()).single.status,
      FindingStatus.confirmed,
    );
  });

  test('rejects an ID that does not match the selected finding', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Spotify',
        primaryDomain: 'spotify.com',
        category: 'Streaming',
        confidence: 0.8,
        evidence: const [],
      ),
    );

    await expectLater(
      repository.updateStatus(
        AccountFinding(
          id: 1,
          serviceName: 'Different service',
          primaryDomain: 'attacker.example',
          category: 'Other',
          confidence: 0.5,
          evidence: const [],
        ),
        FindingStatus.confirmed,
      ),
      throwsStateError,
    );

    expect(
      (await repository.getAll()).single.status,
      FindingStatus.needsReview,
    );
  });

  test('rejects a status update for a missing finding', () async {
    await expectLater(
      repository.updateStatus(
        AccountFinding(
          serviceName: 'Missing',
          primaryDomain: 'missing.example',
          category: 'Test',
          confidence: 0.5,
          evidence: const [],
        ),
        FindingStatus.confirmed,
      ),
      throwsStateError,
    );
  });

  test('updates only the selected row when service identities repeat', () async {
    for (var i = 0; i < 2; i++) {
      await repository.add(
        AccountFinding(
          serviceName: 'Shared service',
          primaryDomain: 'shared.example',
          category: 'Test',
          confidence: 0.5,
          evidence: const [],
        ),
      );
    }

    final findings = await repository.getAll();
    expect(findings.map((finding) => finding.id), [1, 2]);
    await repository.updateStatus(findings.first, FindingStatus.confirmed);

    final updated = await repository.getAll();
    expect(updated.first.status, FindingStatus.confirmed);
    expect(updated.last.status, FindingStatus.needsReview);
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
            description: 'Dominio mittente',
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
  test('persists semantic category with evidence', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Spotify',
        primaryDomain: 'spotify.com',
        category: 'Streaming',
        confidence: 0.9,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.messagePattern,
            description: 'Verifica email',
            observedValue: 'spotify.com',
            semanticCategory: MessageSemanticCategory.accountLifecycle,
          ),
        ],
      ),
    );

    final loaded = await repository.getAll();
    expect(
      loaded.single.evidence.single.semanticCategory,
      MessageSemanticCategory.accountLifecycle,
    );
  });

  test('merges different semantic categories without collapsing them', () async {
    await repository.add(
      AccountFinding(
        serviceName: 'Spotify',
        primaryDomain: 'spotify.com',
        category: 'Streaming',
        confidence: 0.5,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.messagePattern,
            description: 'Newsletter',
            observedValue: 'spotify.com',
            semanticCategory: MessageSemanticCategory.marketing,
          ),
        ],
      ),
    );
    final stored = (await repository.getAll()).single;
    await repository.mergeEvidence(
      stored,
      evidence: const [
        AccountEvidence(
          type: EvidenceType.messagePattern,
          description: 'Conferma account',
          observedValue: 'spotify.com',
          semanticCategory: MessageSemanticCategory.accountLifecycle,
        ),
      ],
      confidence: 0.8,
    );

    final loaded = (await repository.getAll()).single;
    expect(loaded.evidence, hasLength(2));
    expect(
      loaded.evidence.map((item) => item.semanticCategory).toSet(),
      {
        MessageSemanticCategory.marketing,
        MessageSemanticCategory.accountLifecycle,
      },
    );
    expect(loaded.confidence, 0.8);
  });

}
