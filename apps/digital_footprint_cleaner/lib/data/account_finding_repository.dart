import 'package:drift/drift.dart';

import '../domain/account_finding.dart';
import '../domain/account_quality.dart';
import 'app_database.dart' hide AccountFinding;

/// Safe diagnostic categories. Never expose raw database exceptions, SQL,
/// paths or message-derived evidence in the UI or production logs.
class LocalDatabaseFailure implements Exception {
  const LocalDatabaseFailure(this.code);
  final String code;

  factory LocalDatabaseFailure.from(Object error, String operation) {
    if (error is LocalDatabaseFailure) return error;
    final detail = error.toString().toLowerCase();
    final kind = detail.contains('no such table') ? 'missing_table'
        : detail.contains('no such column') || detail.contains('has no column') ? 'missing_column'
        : detail.contains('duplicate column') || detail.contains('already exists') ? 'migration_conflict'
        : detail.contains('failed to load dynamic library') || detail.contains('dlopen') || detail.contains('native asset') || detail.contains('failed to lookup symbol') || detail.contains('couldn\'t resolve native function') ? 'native_library'
        : detail.contains('database is locked') || detail.contains('database is busy') ? 'locked'
        : detail.contains('unable to open database') || detail.contains('permission denied') ? 'open'
        : detail.contains('database disk image is malformed') || detail.contains('not a database') ? 'corrupt'
        : detail.contains('constraint') ? 'constraint'
        : error is ArgumentError && error.name == 'confidence' ? 'invalid_confidence'
        : error is ArgumentError && error.name == 'id' ? 'invalid_id'
        : detail.contains('no enum value') || detail.contains('no element') ? 'invalid_enum'
        : error is ArgumentError || error is TypeError ? 'invalid_data'
        : error is UnsupportedError ? 'unsupported'
        : error is StateError ? 'state'
        : 'unknown';
    return LocalDatabaseFailure('db_${operation}_$kind');
  }
}

/// Asynchronous local contract for storing and reviewing discovered accounts.
abstract interface class AccountFindingRepository {
  Future<List<AccountFinding>> getAll();

  Future<void> add(AccountFinding finding);

  /// Adds previously unseen evidence to an existing finding without changing
  /// its review status or duplicating evidence already stored for that domain.
  Future<void> mergeEvidence(
    AccountFinding finding, {
    required List<AccountEvidence> evidence,
    required double confidence,
  });

  Future<void> updateStatus(AccountFinding finding, FindingStatus status);

  /// Persists one explicit decision for every known alias of a service.
  Future<void> decideService(AccountFinding finding, FindingStatus status);
}

/// Lightweight repository retained for the demo UI and fast unit tests.
AccountFinding _findingWithId(AccountFinding finding, int id) {
  return AccountFinding(
    id: id,
    serviceName: finding.serviceName,
    primaryDomain: finding.primaryDomain,
    category: finding.category,
    confidence: finding.confidence,
    evidence: finding.evidence,
    status: finding.status,
  );
}

class InMemoryAccountFindingRepository implements AccountFindingRepository {
  InMemoryAccountFindingRepository(List<AccountFinding> initialFindings)
      : _findings = List<AccountFinding>.generate(
          initialFindings.length,
          (index) => _findingWithId(initialFindings[index], index + 1),
        ),
        _nextId = initialFindings.length + 1;

  List<AccountFinding> _findings;
  int _nextId;

  @override
  Future<List<AccountFinding>> getAll() async =>
      List<AccountFinding>.unmodifiable(_findings);

  @override
  Future<void> add(AccountFinding finding) async {
    if (finding.id != null) {
      throw StateError('Cannot add a finding that already has a persisted identity.');
    }
    _findings.add(_findingWithId(finding, _nextId++));
  }

  @override
  Future<void> mergeEvidence(
    AccountFinding finding, {
    required List<AccountEvidence> evidence,
    required double confidence,
  }) async {
    final id = finding.id;
    if (id == null) {
      throw StateError('Cannot merge evidence into a finding without an identity.');
    }
    final index = _findings.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('No finding exists with identity $id.');
    final stored = _findings[index];
    if (stored.primaryDomain != finding.primaryDomain ||
        stored.serviceName != finding.serviceName) {
      throw StateError('Finding identity $id does not match the stored record.');
    }
    final merged = <String, AccountEvidence>{
      for (final item in stored.evidence)
        '${item.type.name}|${(item.observedValue ?? '').toLowerCase()}|${item.semanticCategory?.name ?? ''}': item,
    };
    for (final item in evidence) {
      final key = '${item.type.name}|${(item.observedValue ?? '').toLowerCase()}|${item.semanticCategory?.name ?? ''}';
      merged.putIfAbsent(key, () => item);
    }
    _findings[index] = stored.copyWith(
      confidence: confidence > stored.confidence ? confidence : stored.confidence,
      evidence: merged.values.toList(growable: false),
    );
  }

  @override
  Future<void> updateStatus(AccountFinding finding, FindingStatus status) async {
    final id = finding.id;
    if (id == null) {
      throw StateError('Cannot update a finding without a persisted identity.');
    }

    final index = _findings.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw StateError('No finding exists with identity $id.');
    }

    final storedFinding = _findings[index];
    if (storedFinding.serviceName != finding.serviceName ||
        storedFinding.primaryDomain != finding.primaryDomain) {
      throw StateError('Finding identity $id does not match the stored record.');
    }

    _findings[index] = storedFinding.copyWith(status: status);
  }

  @override
  Future<void> decideService(AccountFinding finding, FindingStatus status) async {
    final index = _findings.indexWhere((f) => f.id == finding.id &&
        f.primaryDomain == finding.primaryDomain && f.serviceName == finding.serviceName);
    if (finding.id == null || index < 0) throw StateError('Servizio non disponibile.');
    final key = serviceGroupKey(_findings[index].primaryDomain);
    validateServiceDecision(key, status);
    _findings = _findings.map((f) => serviceGroupKey(f.primaryDomain) == key
        ? f.copyWith(status: status) : f).toList();
  }
}

/// Explicitly labelled sample data; never sourced from Gmail.
InMemoryAccountFindingRepository createDemoAccountFindingRepository() {
  return InMemoryAccountFindingRepository([
    AccountFinding(
      serviceName: 'Spotify',
      primaryDomain: 'spotify.com',
      category: 'Entertainment',
      confidence: 0.92,
      evidence: const [
        AccountEvidence(
          type: EvidenceType.senderDomain,
          description: 'Dominio mittente rilevato nei dati dimostrativi',
          observedValue: 'spotify.com',
        ),
      ],
    ),
    AccountFinding(
      serviceName: 'Dropbox',
      primaryDomain: 'dropbox.com',
      category: 'Cloud storage',
      confidence: 0.86,
      evidence: const [
        AccountEvidence(
          type: EvidenceType.linkDomain,
          description: 'Dominio link rilevato nei dati dimostrativi',
          observedValue: 'https://www.dropbox.com/account',
        ),
      ],
    ),
  ]);
}

/// SQLite-backed implementation. The UI remains independent of Drift.
class DriftAccountFindingRepository implements AccountFindingRepository {
  DriftAccountFindingRepository(this._database);

  final AppDatabase _database;

  AppDatabase get database => _database;

  @override
  Future<List<AccountFinding>> getAll() async {
    // Keep the findings and evidence reads on the same database snapshot.
    var stage = 'open';
    try {
    await _database.ensureReady();
    stage = 'findings';
    return await _database.transaction<List<AccountFinding>>(() async {
    final rows = await (_database.select(_database.accountFindings)
          ..orderBy([(row) => OrderingTerm.asc(row.id)]))
        .get();

    if (rows.isEmpty) {
      return const <AccountFinding>[];
    }

    // Load all evidence in one query instead of issuing one query per finding.
    stage = 'evidence';
    final evidenceRows = await (_database.select(_database.accountEvidenceEntries)
          ..orderBy([
            (row) => OrderingTerm.asc(row.findingId),
            (row) => OrderingTerm.asc(row.id),
          ]))
        .get();

    final evidenceByFindingId = <int, List<AccountEvidence>>{};
    for (final evidence in evidenceRows) {
      evidenceByFindingId
          .putIfAbsent(evidence.findingId, () => [])
          .add(
            AccountEvidence(
              type: evidence.type,
              description: evidence.description,
              observedAt: evidence.observedAt,
              observedValue: evidence.observedValue,
              semanticCategory: evidence.semanticCategory,
            ),
          );
    }

    stage = 'mapping';
    return List<AccountFinding>.unmodifiable(
      rows.map(
          (row) => AccountFinding(
            id: row.id,
            serviceName: row.serviceName,
            primaryDomain: row.primaryDomain,
            category: row.category,
            confidence: row.confidence,
            status: row.status,
            evidence: List<AccountEvidence>.unmodifiable(
              evidenceByFindingId[row.id] ?? const [],
            ),
          ),
        ),
    );
  
    });
    } catch (error) {
      throw LocalDatabaseFailure.from(error, 'read_$stage');
    }
  }

  /// Commit each cumulative scan checkpoint atomically, minimizing SQLite round trips.
  Future<int> saveScanFindings(List<AccountFinding> findings) async {
    try {
    await _database.ensureReady();
    return await _database.transaction(() async {
      if (findings.isEmpty) {
        // Preflight: start a real write statement without modifying any row.
        await _database.customStatement('UPDATE account_findings SET confidence = confidence WHERE 0');
      }
      final rows = await _database.select(_database.accountFindings).get();
      final byDomain = {for (final row in rows) row.primaryDomain.toLowerCase(): row};
      final incoming = {for (final finding in findings) finding.primaryDomain.toLowerCase(): finding};
      final missing = incoming.entries.where((entry) => !byDomain.containsKey(entry.key)).toList();
      if (missing.isNotEmpty) {
        await _database.batch((batch) {
          batch.insertAll(_database.accountFindings, missing.map((entry) {
            final finding = entry.value;
            return AccountFindingsCompanion.insert(
              serviceName: finding.serviceName,
              primaryDomain: finding.primaryDomain,
              category: finding.category,
              confidence: finding.confidence,
              status: finding.status,
            );
          }).toList());
        });
        final updated = await _database.select(_database.accountFindings).get();
        byDomain.addAll({for (final row in updated) row.primaryDomain.toLowerCase(): row});
      }

      final evidenceRows = await _database.select(_database.accountEvidenceEntries).get();
      final known = <int, Set<String>>{};
      for (final row in evidenceRows) {
        known.putIfAbsent(row.findingId, () => <String>{}).add(
          '${row.type.name}|${(row.observedValue ?? '').toLowerCase()}|${row.semanticCategory?.name ?? ''}');
      }
      final additions = <AccountEvidenceEntriesCompanion>[];
      for (final entry in incoming.entries) {
        final stored = byDomain[entry.key]!;
        final finding = entry.value;
        final keys = known.putIfAbsent(stored.id, () => <String>{});
        for (final item in finding.evidence) {
          if (!keys.add('${item.type.name}|${(item.observedValue ?? '').toLowerCase()}|${item.semanticCategory?.name ?? ''}')) continue;
          additions.add(AccountEvidenceEntriesCompanion.insert(
            findingId: stored.id,
            type: item.type,
            description: item.description,
            observedAt: Value(item.observedAt),
            observedValue: Value(item.observedValue),
            semanticCategory: Value(item.semanticCategory),
          ));
        }
        if (finding.confidence > stored.confidence) {
          await (_database.update(_database.accountFindings)
                ..where((row) => row.id.equals(stored.id)))
              .write(AccountFindingsCompanion(confidence: Value(finding.confidence)));
        }
      }
      if (additions.isNotEmpty) {
        await _database.batch((batch) {
          batch.insertAll(_database.accountEvidenceEntries, additions);
        });
      }
      return missing.length;
    });
    } catch (error) {
      throw LocalDatabaseFailure.from(error, 'write');
    }
  }

  /// Adds a finding and its evidence atomically.
  @override
  Future<void> add(AccountFinding finding) async {
    if (finding.id != null) {
      throw StateError('Cannot add a finding that already has a persisted identity.');
    }
    await _database.transaction(() async {
      final findingId = await _database.into(_database.accountFindings).insert(
            AccountFindingsCompanion.insert(
              serviceName: finding.serviceName,
              primaryDomain: finding.primaryDomain,
              category: finding.category,
              confidence: finding.confidence,
              status: finding.status,
            ),
          );

      for (final evidence in finding.evidence) {
        await _database.into(_database.accountEvidenceEntries).insert(
              AccountEvidenceEntriesCompanion.insert(
                findingId: findingId,
                type: evidence.type,
                description: evidence.description,
                observedAt: Value(evidence.observedAt),
                observedValue: Value(evidence.observedValue),
                semanticCategory: Value(evidence.semanticCategory),
              ),
            );
      }
    });
  }

  @override
  Future<void> mergeEvidence(
    AccountFinding finding, {
    required List<AccountEvidence> evidence,
    required double confidence,
  }) async {
    final id = finding.id;
    if (id == null) {
      throw StateError('Cannot merge evidence into a finding without an identity.');
    }
    await _database.transaction(() async {
      final rows = await (_database.select(_database.accountFindings)
            ..where((row) => row.id.equals(id)))
          .get();
      if (rows.isEmpty) throw StateError('No finding exists with identity $id.');
      final stored = rows.single;
      if (stored.primaryDomain != finding.primaryDomain ||
          stored.serviceName != finding.serviceName) {
        throw StateError('Finding identity $id does not match the stored record.');
      }

      final existingRows = await (_database.select(_database.accountEvidenceEntries)
            ..where((row) => row.findingId.equals(id)))
          .get();
      final knownEvidence = existingRows
          .map((row) => '${row.type.name}|${(row.observedValue ?? '').toLowerCase()}|${row.semanticCategory?.name ?? ''}')
          .toSet();

      for (final item in evidence) {
        final key = '${item.type.name}|${(item.observedValue ?? '').toLowerCase()}|${item.semanticCategory?.name ?? ''}';
        if (!knownEvidence.add(key)) continue;
        await _database.into(_database.accountEvidenceEntries).insert(
          AccountEvidenceEntriesCompanion.insert(
            findingId: id,
            type: item.type,
            description: item.description,
            observedAt: Value(item.observedAt),
            observedValue: Value(item.observedValue),
            semanticCategory: Value(item.semanticCategory),
          ),
        );
      }

      if (confidence > stored.confidence) {
        await (_database.update(_database.accountFindings)
              ..where((row) => row.id.equals(id)))
            .write(AccountFindingsCompanion(confidence: Value(confidence)));
      }
    });
  }

  @override
  Future<void> updateStatus(AccountFinding finding, FindingStatus status) async {
    final id = finding.id;
    if (id == null) {
      throw StateError('Cannot update a finding without a persisted identity.');
    }

    await _database.transaction(() async {
      final rows = await (_database.select(_database.accountFindings)
            ..where((row) => row.id.equals(id)))
          .get();

      if (rows.isEmpty) {
        throw StateError('No finding exists with identity $id.');
      }

      final storedFinding = rows.single;
      if (storedFinding.serviceName != finding.serviceName ||
          storedFinding.primaryDomain != finding.primaryDomain) {
        throw StateError('Finding identity $id does not match the stored record.');
      }

      final updatedRows = await (_database.update(_database.accountFindings)
            ..where((row) => row.id.equals(id)))
          .write(AccountFindingsCompanion(status: Value(status)));

      if (updatedRows != 1) {
        throw StateError(
          'Expected to update finding $id, updated $updatedRows rows.',
        );
      }
    });
  }
  @override
  Future<void> decideService(AccountFinding finding, FindingStatus status) async {
    if (finding.id == null) throw StateError('Servizio non disponibile.');
    await _database.ensureReady();
    await _database.transaction(() async {
      final rows = await _database.select(_database.accountFindings).get();
      final matches = rows.where((row) => row.id == finding.id &&
          row.primaryDomain == finding.primaryDomain && row.serviceName == finding.serviceName);
      if (matches.isEmpty) throw StateError('Servizio non disponibile.');
      final key = serviceGroupKey(matches.single.primaryDomain);
      validateServiceDecision(key, status);
      final ids = rows.where((row) => serviceGroupKey(row.primaryDomain) == key)
          .map((row) => row.id).toList();
      // One transaction: a group must never contain a half-written decision.
      final changed = await (_database.update(_database.accountFindings)
            ..where((row) => row.id.isIn(ids)))
          .write(AccountFindingsCompanion(status: Value(status)));
      if (changed != ids.length) throw StateError('Decisione incompleta.');
    });
  }

}

