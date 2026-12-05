import 'package:drift/drift.dart';

import '../domain/account_finding.dart';
import 'app_database.dart' hide AccountFinding;

/// Asynchronous local contract for storing and reviewing discovered accounts.
abstract interface class AccountFindingRepository {
  Future<List<AccountFinding>> getAll();

  Future<void> add(AccountFinding finding);

  Future<void> updateStatus(AccountFinding finding, FindingStatus status);
}

/// Lightweight repository retained for the demo UI and fast unit tests.
class InMemoryAccountFindingRepository implements AccountFindingRepository {
  InMemoryAccountFindingRepository(List<AccountFinding> initialFindings)
      : _findings = List<AccountFinding>.of(initialFindings);

  List<AccountFinding> _findings;

  @override
  Future<List<AccountFinding>> getAll() async =>
      List<AccountFinding>.unmodifiable(_findings);

  @override
  Future<void> add(AccountFinding finding) async {
    _findings.add(finding);
  }

  @override
  Future<void> updateStatus(AccountFinding finding, FindingStatus status) async {
    final matches = _findings
        .where((item) =>
            item.serviceName == finding.serviceName &&
            item.primaryDomain == finding.primaryDomain)
        .toList();

    if (matches.length != 1) {
      throw StateError(
        'Expected exactly one finding for '
        '${finding.serviceName} (${finding.primaryDomain}), '
        'found ${matches.length}.',
      );
    }

    final index = _findings.indexOf(matches.single);
    _findings[index] = _findings[index].copyWith(status: status);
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
    final rows = await (_database.select(_database.accountFindings)
          ..orderBy([(row) => OrderingTerm.asc(row.id)]))
        .get();

    if (rows.isEmpty) {
      return [];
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
            ),
          );
    }

    return List<AccountFinding>.unmodifiable(
      rows.map(
          (row) => AccountFinding(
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
  }

  /// Adds a finding and its evidence atomically.
  @override
  Future<void> add(AccountFinding finding) async {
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
              ),
            );
      }
    });
  }

  @override
  Future<void> updateStatus(AccountFinding finding, FindingStatus status) async {
    final rows = await (_database.select(_database.accountFindings)
          ..where((row) =>
              row.serviceName.equals(finding.serviceName) &
              row.primaryDomain.equals(finding.primaryDomain)))
        .get();

    if (rows.length != 1) {
      throw StateError(
        'Expected exactly one finding for '
        '${finding.serviceName} (${finding.primaryDomain}), '
        'found ${rows.length}.',
      );
    }

    await (_database.update(_database.accountFindings)
          ..where((row) => row.id.equals(rows.single.id)))
        .write(AccountFindingsCompanion(status: Value(status)));
  }
}
