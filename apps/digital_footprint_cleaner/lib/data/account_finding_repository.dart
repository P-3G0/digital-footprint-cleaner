import 'package:drift/drift.dart';

import '../domain/account_finding.dart';
import 'app_database.dart' hide AccountFinding;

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
}

String _evidenceKey(EvidenceType type, String? value, MessageSemanticCategory? category) =>
    '${type.name}|${(value ?? '').toLowerCase()}|${category?.name ?? ''}';

bool _isNewer(DateTime? candidate, DateTime? previous) =>
    candidate != null && (previous == null || candidate.isAfter(previous));

Map<String, AccountEvidence> _newestEvidence(Iterable<AccountEvidence> items) {
  final result = <String, AccountEvidence>{};
  for (final item in items) {
    final key = _evidenceKey(item.type, item.observedValue, item.semanticCategory);
    final old = result[key];
    if (old == null || _isNewer(item.observedAt, old.observedAt)) {
      result[key] = item;
    }
  }
  return result;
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
    final merged = _newestEvidence([...stored.evidence, ...evidence]);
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

  @override
  Future<List<AccountFinding>> getAll() async {
    // Keep the findings and evidence reads on the same database snapshot.
    return _database.transaction(() async {
    final rows = await (_database.select(_database.accountFindings)
          ..orderBy([(row) => OrderingTerm.asc(row.id)]))
        .get();

    if (rows.isEmpty) {
      return const [];
    }

    // Load all evidence in one query instead of issuing one query per finding.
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
  }

  /// Adds a finding and its evidence atomically.
  @override
  Future<void> add(AccountFinding finding) async {
    if (finding.id != null) {
      throw StateError('Cannot add a finding that already has a persisted identity.');
    }
    print('DFC_REPOSITORY_ADD: before transaction');
    await _database.transaction(() async {
      print('DFC_REPOSITORY_ADD: transaction entered');
      print('DFC_REPOSITORY_ADD: before finding insert');
      final findingId = await _database.into(_database.accountFindings).insert(
            AccountFindingsCompanion.insert(
              serviceName: finding.serviceName,
              primaryDomain: finding.primaryDomain,
              category: finding.category,
              confidence: finding.confidence,
              status: finding.status,
            ),
          );
      print('DFC_REPOSITORY_ADD: finding inserted');

      for (final evidence in finding.evidence) {
        print('DFC_REPOSITORY_ADD: before evidence insert');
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
        print('DFC_REPOSITORY_ADD: evidence inserted');
      }
      print('DFC_REPOSITORY_ADD: transaction callback complete');
    });
    print('DFC_REPOSITORY_ADD: transaction committed');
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
      final knownEvidence = {
        for (final row in existingRows)
          _evidenceKey(row.type, row.observedValue, row.semanticCategory): row,
      };

      for (final entry in _newestEvidence(evidence).entries) {
        final item = entry.value;
        final previous = knownEvidence[entry.key];
        if (previous != null) {
          if (_isNewer(item.observedAt, previous.observedAt)) {
            await (_database.update(_database.accountEvidenceEntries)
                  ..where((row) => row.id.equals(previous.id)))
                .write(AccountEvidenceEntriesCompanion(
                  observedAt: Value(item.observedAt),
                  description: Value(item.description),
                ));
          }
          continue;
        }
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
}
