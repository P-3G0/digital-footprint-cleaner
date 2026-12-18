import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../domain/account_finding.dart';

part 'app_database.g.dart';

class AccountFindings extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get serviceName => text()();

  TextColumn get primaryDomain => text()();

  TextColumn get category => text()();

  RealColumn get confidence => real()();

  TextColumn get status => textEnum<FindingStatus>()();
}

class AccountEvidenceEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get findingId =>
      integer().references(AccountFindings, #id, onDelete: KeyAction.cascade)();

  TextColumn get type => textEnum<EvidenceType>()();

  TextColumn get description => text()();

  DateTimeColumn get observedAt => dateTime().nullable()();

  TextColumn get observedValue => text().nullable()();

  TextColumn get semanticCategory =>
      textEnum<MessageSemanticCategory>().nullable()();
}

@DriftDatabase(tables: [AccountFindings, AccountEvidenceEntries])
class AppDatabase extends _$AppDatabase {
  /// Opens the persistent database in the platform's application storage.
  ///
  /// Web deployments must provide the matching Drift WASM and worker assets
  /// before this constructor is used in the web application.
  AppDatabase.defaults()
      : super(driftDatabase(
          name: 'digital_footprint_cleaner',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
          ),
        ));

  /// Accepts a custom executor for tests and controlled integrations.
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 3;

  Future<void> _createConfidenceTriggers() async {
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS account_findings_confidence_insert
      BEFORE INSERT ON account_findings
      FOR EACH ROW
      WHEN NEW.confidence < 0 OR NEW.confidence > 1
      BEGIN
        SELECT RAISE(ABORT, 'confidence must be between 0 and 1');
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS account_findings_confidence_update
      BEFORE UPDATE OF confidence ON account_findings
      FOR EACH ROW
      WHEN NEW.confidence < 0 OR NEW.confidence > 1
      BEGIN
        SELECT RAISE(ABORT, 'confidence must be between 0 and 1');
      END;
    ''');
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createConfidenceTriggers();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await _createConfidenceTriggers();
          }
          if (from < 3) {
            await m.addColumn(
              accountEvidenceEntries,
              accountEvidenceEntries.semanticCategory,
            );
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
