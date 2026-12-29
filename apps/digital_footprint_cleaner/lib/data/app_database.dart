import 'package:drift/drift.dart';
import 'database_connection.dart'
    if (dart.library.io) 'database_connection_native.dart';

import '../domain/account_finding.dart';

part 'app_database.g.dart';

/// Versions predating the current model may have stored qualified enum names
/// or unknown values. Decode without changing the original SQLite rows.
/// The fallback is deliberately not a confirmed account or strong evidence.
class LegacyEnumConverter<T extends Enum> extends TypeConverter<T, String> {
  const LegacyEnumConverter(this.values, this.fallback, this.prefix);
  final List<T> values;
  final T fallback;
  final String prefix;

  @override
  T fromSql(String fromDb) {
    final raw = fromDb.trim();
    for (final value in values) {
      if (raw == value.name || raw == '$prefix.${value.name}') return value;
    }
    return fallback;
  }

  @override
  String toSql(T value) => value.name;
}

class AccountFindings extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get serviceName => text()();

  TextColumn get primaryDomain => text()();

  TextColumn get category => text()();

  RealColumn get confidence => real()();

  TextColumn get status => text().map(const LegacyEnumConverter<FindingStatus>(FindingStatus.values, FindingStatus.legacyReview, 'FindingStatus'))();
}

class AccountEvidenceEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get findingId =>
      integer().references(AccountFindings, #id, onDelete: KeyAction.cascade)();

  TextColumn get type => text().map(const LegacyEnumConverter<EvidenceType>(EvidenceType.values, EvidenceType.legacyUnknown, 'EvidenceType'))();

  TextColumn get description => text()();

  DateTimeColumn get observedAt => dateTime().nullable()();

  TextColumn get observedValue => text().nullable()();

  TextColumn get semanticCategory =>
      text().map(const LegacyEnumConverter<MessageSemanticCategory>(MessageSemanticCategory.values, MessageSemanticCategory.legacyUnknown, 'MessageSemanticCategory')).nullable()();
}

class ErasureJobs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get domain => text()();
  TextColumn get accountLabel => text()();
  IntColumn get recipeVersion => integer()();
  TextColumn get state => text()();
  DateTimeColumn get consentAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get dueAt => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {domain, accountLabel},
      ];
}

class ErasureEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get jobId =>
      integer().references(ErasureJobs, #id, onDelete: KeyAction.cascade)();
  TextColumn get state => text()();
  DateTimeColumn get createdAt => dateTime()();
}

@DriftDatabase(tables: [
  AccountFindings,
  AccountEvidenceEntries,
  ErasureJobs,
  ErasureEvents,
])
class AppDatabase extends _$AppDatabase {
  /// Opens the persistent database in the platform's application storage.
  ///
  /// Web deployments must provide the matching Drift WASM and worker assets
  /// before this constructor is used in the web application.
  AppDatabase.defaults()
      : super(openDfcDatabase());

  /// Accepts a custom executor for tests and controlled integrations.
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 5;

  // Open and migrate once outside any repository transaction. Concurrent
  // Dashboard/Accounts requests share the same initialization future.
  Future<void>? _opening;
  Future<void> ensureReady() async {
    final attempt = _opening ??= _openAndCheck();
    try {
      await attempt;
    } catch (_) {
      if (identical(_opening, attempt)) _opening = null;
      rethrow;
    }
  }

  Future<void> _openAndCheck() async {
    await customSelect('SELECT 1').getSingle();
  }

  // Additive and idempotent: repair legacy or partially migrated schemas
  // without deleting findings, review decisions, or erasure history.
  Future<void> _ensureSchema(Migrator m) async {
    final tables = (await customSelect("SELECT name FROM sqlite_master WHERE type = 'table'").get())
        .map((row) => row.read<String>('name')).toSet();
    if (!tables.contains('account_findings')) await m.createTable(accountFindings);
    if (!tables.contains('account_evidence_entries')) {
      await m.createTable(accountEvidenceEntries);
    } else {
      final columns = (await customSelect('PRAGMA table_info(account_evidence_entries)').get())
          .map((row) => row.read<String>('name')).toSet();
      if (!columns.contains('semantic_category')) {
        await m.addColumn(accountEvidenceEntries, accountEvidenceEntries.semanticCategory);
      }
    }
    if (!tables.contains('erasure_jobs')) await m.createTable(erasureJobs);
    if (!tables.contains('erasure_events')) await m.createTable(erasureEvents);
    await _createConfidenceTriggers();
  }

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
        onCreate: _ensureSchema,
        onUpgrade: (m, from, to) => _ensureSchema(m),
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

