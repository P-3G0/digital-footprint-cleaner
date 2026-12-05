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
}

@DriftDatabase(tables: [AccountFindings, AccountEvidenceEntries])
class AppDatabase extends _$AppDatabase {
  /// Opens the persistent database in the platform's application storage.
  ///
  /// Web deployments must provide the matching Drift WASM and worker assets
  /// before this constructor is used in the web application.
  AppDatabase.defaults()
      : super(driftDatabase(name: 'digital_footprint_cleaner'));

  /// Accepts a custom executor for tests and controlled integrations.
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
