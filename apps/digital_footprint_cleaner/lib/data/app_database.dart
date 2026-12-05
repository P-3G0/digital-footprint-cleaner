import 'package:drift/drift.dart';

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
