import 'dart:io';

import 'package:digital_footprint_cleaner/data/app_database.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('upgrades a version 1 database and preserves existing data', () async {
    final directory =
        await Directory.systemTemp.createTemp('digital-footprint-migration-');
    final file = File('${directory.path}/legacy.sqlite');

    final database = AppDatabase(
      NativeDatabase(
        file,
        setup: (db) {
          // Recreate the version 1 schema: the same tables, before the
          // confidence triggers (v2) and semantic evidence column (v3).
          db.execute('''
            CREATE TABLE account_findings (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              service_name TEXT NOT NULL,
              primary_domain TEXT NOT NULL,
              category TEXT NOT NULL,
              confidence REAL NOT NULL,
              status TEXT NOT NULL
            )
          ''');
          db.execute('''
            CREATE TABLE account_evidence_entries (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              finding_id INTEGER NOT NULL
                REFERENCES account_findings (id) ON DELETE CASCADE,
              type TEXT NOT NULL,
              description TEXT NOT NULL,
              observed_at INTEGER NULL,
              observed_value TEXT NULL
            )
          ''');
          db.execute("""
            INSERT INTO account_findings
              (id, service_name, primary_domain, category, confidence, status)
            VALUES (7, 'Spotify', 'spotify.com', 'Streaming', 0.8, 'needsReview')
          """);
          db.execute("""
            INSERT INTO account_evidence_entries
              (id, finding_id, type, description, observed_at, observed_value)
            VALUES
              (11, 7, 'senderDomain', 'Legacy sender', NULL, 'spotify.com')
          """);
          db.execute('PRAGMA user_version = 1');
        },
      ),
    );

    try {
      // Opening the database runs the v1 -> v4 migration.
      await database.customSelect('SELECT 1').get();
      // Compare the migrated database with the schema produced by a fresh v4 install.
      await database.validateDatabaseSchema();

      final findings = await database.select(database.accountFindings).get();
      final evidence =
          await database.select(database.accountEvidenceEntries).get();

      expect(database.schemaVersion, 4);
      expect(findings, hasLength(1));
      expect(findings.single.id, 7);
      expect(findings.single.serviceName, 'Spotify');
      expect(evidence, hasLength(1));
      expect(evidence.single.id, 11);
      expect(evidence.single.findingId, 7);
      expect(evidence.single.observedValue, 'spotify.com');
      expect(evidence.single.semanticCategory, isNull);

      await expectLater(
        database.customStatement("""
          INSERT INTO account_findings
            (service_name, primary_domain, category, confidence, status)
          VALUES ('Invalid', 'invalid.example', 'Test', 1.01, 'needsReview')
        """),
        throwsA(isA<Exception>()),
      );

      await expectLater(
        database.customStatement(
          'UPDATE account_findings SET confidence = -0.01 WHERE id = 7',
        ),
        throwsA(isA<Exception>()),
      );

      // A rejected update must leave the legacy row unchanged.
      final preserved = await database.select(database.accountFindings).get();
      expect(preserved.single.confidence, 0.8);
    } finally {
      await database.close();
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
    }
  });
}

