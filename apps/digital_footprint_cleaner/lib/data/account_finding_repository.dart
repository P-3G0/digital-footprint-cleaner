import 'package:drift/drift.dart';

import '../domain/account_finding.dart';
import 'app_database.dart';

/// Asynchronous local contract for reading and updating discovered accounts.
abstract interface class AccountFindingRepository {
  Future<List<AccountFinding>> getAll();

  Future<void> updateStatus(int index, FindingStatus status);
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

    final findings = <AccountFinding>[];
    for (final row in rows) {
      final evidenceRows = await (_database.select(
        _database.accountEvidenceEntries,
      )..where((evidence) => evidence.findingId.equals(row.id)))
          .get();

      findings.add(
        AccountFinding(
          serviceName: row.serviceName,
          primaryDomain: row.primaryDomain,
          category: row.category,
          confidence: row.confidence,
          status: row.status,
          evidence: evidenceRows
              .map(
                (evidence) => AccountEvidence(
                  type: evidence.type,
                  description: evidence.description,
                  observedAt: evidence.observedAt,
                  observedValue: evidence.observedValue,
                ),
              )
              .toList(growable: false),
        ),
      );
    }
    return findings;
  }

  /// Adds a finding and its evidence atomically.
  Future<void> add(AccountFinding finding) async {
    await _database.transaction(() async {
      final findingId = await _database.into(_database.accountFindings).insert(
            AccountFindingsCompanion.insert(
              serviceName: finding.serviceName,
              primaryDomain: finding.primaryDomain,
              category: finding.category,
              confidence: finding.confidence,
              status: Value(finding.status),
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
  Future<void> updateStatus(int index, FindingStatus status) async {
    final rows = await (_database.select(_database.accountFindings)
          ..orderBy([(row) => OrderingTerm.asc(row.id)]))
        .get();

    if (index < 0 || index >= rows.length) {
      throw RangeError.index(index, rows, 'index');
    }

    await (_database.update(_database.accountFindings)
          ..where((row) => row.id.equals(rows[index].id)))
        .write(AccountFindingsCompanion(status: Value(status)));
  }
}
