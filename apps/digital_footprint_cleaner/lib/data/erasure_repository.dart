import 'package:drift/drift.dart';

import '../domain/smart_eraser/erasure.dart';
import 'app_database.dart' hide AccountFinding;
import '../domain/account_finding.dart';
import '../domain/account_quality.dart';

class ErasureRepository {
  ErasureRepository(this.database, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDatabase database;
  final DateTime Function() _clock;

  Future<List<ErasureJob>> list() =>
      (database.select(database.erasureJobs)
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .get();

  Future<int> prepare(
    ErasureRecipe recipe,
    String label, {
    required bool ownershipConfirmed,
    required bool impactAcknowledged,
  }) async {
    if (!ownershipConfirmed || !impactAcknowledged) {
      throw StateError('Conferma proprietà e conseguenze.');
    }
    if (isProtectedAccountDomain(recipe.domain) || hasAnomalousRepeatedHost(recipe.domain)) {
      throw StateError('Account protetto o dominio anomalo.');
    }
    final alias = normalizeAccountLabel(label);
    return database.transaction(() => _prepareInTransaction(recipe, alias));
  }

  /// Must be called within the enclosing write transaction.
  Future<int> _prepareInTransaction(ErasureRecipe recipe, String alias) async {
    if (isProtectedAccountDomain(recipe.domain) || hasAnomalousRepeatedHost(recipe.domain)) {
      throw StateError('Account protetto o dominio anomalo.');
    }
    final existing = await (database.select(database.erasureJobs)
          ..where((t) =>
              t.domain.equals(recipe.domain) & t.accountLabel.equals(alias)))
        .getSingleOrNull();
    if (existing != null) return existing.id;
    final now = _clock().toUtc();
    final id = await database.into(database.erasureJobs).insert(
          ErasureJobsCompanion.insert(
            domain: recipe.domain,
            accountLabel: alias,
            recipeVersion: recipe.version,
            state: ErasureState.prepared.name,
            consentAt: now,
            updatedAt: now,
          ),
        );
    await database.into(database.erasureEvents).insert(
          ErasureEventsCompanion.insert(
            jobId: id,
            state: ErasureState.prepared.name,
            createdAt: now,
          ),
        );
    return id;
  }

  /// Prepares one job per discovered domain using a local identifier.
  /// No network calls; all selected records are validated in the same transaction.
  Future<List<int>> prepareFindings(
    List<AccountFinding> selected,
    List<ErasureRecipe> catalog, {
    required bool ownershipConfirmed,
    required bool impactAcknowledged,
  }) async {
    if (!ownershipConfirmed || !impactAcknowledged || selected.isEmpty) {
      throw StateError('Conferma i servizi selezionati e le conseguenze.');
    }
    return database.transaction(() async {
      final current = await database.select(database.accountFindings).get();
      final byId = {for (final finding in current) finding.id: finding};
      // Trust only persisted evidence, not data supplied by a caller/UI.
      final evidence = await database.select(database.accountEvidenceEntries).get();
      final strongIds = evidence.where((item) =>
          item.type == EvidenceType.messagePattern &&
          (item.semanticCategory == MessageSemanticCategory.accountLifecycle ||
              item.semanticCategory == MessageSemanticCategory.accountSecurity))
          .map((item) => item.findingId).toSet();
      final existing = await list();
      final queued = existing.map((job) => serviceGroupKey(job.domain)).toSet();
      final catalogByDomain = {for (final recipe in catalog) recipe.domain: recipe};
      final ids = <int>[];
      for (final item in selected) {
        final stored = byId[item.id];
        if (stored == null || stored.status == FindingStatus.dismissed || stored.status == FindingStatus.legacyReview ||
            stored.primaryDomain != item.primaryDomain || stored.serviceName != item.serviceName) {
          throw StateError('Un servizio selezionato non è più disponibile.');
        }
        if (isProtectedAccountDomain(stored.primaryDomain) ||
            hasAnomalousRepeatedHost(stored.primaryDomain) ||
            (stored.status != FindingStatus.confirmed &&
                (!strongIds.contains(stored.id) || stored.category.startsWith('Infrastruttura email')))) {
          throw StateError('Conferma prima gli account privi di evidenza di registrazione.');
        }
        final domain = stored.primaryDomain.toLowerCase().trim();
        if (!queued.add(serviceGroupKey(domain))) continue;
        final recipe = catalogByDomain[serviceGroupKey(domain)] ?? catalogByDomain[domain] ?? ErasureRecipe.unlisted(domain, stored.serviceName);
        final id = await _prepareInTransaction(recipe, normalizeAccountLabel('servizio ${stored.id}'));
        ids.add(id);
      }
      return ids;
    });
  }

  Future<void> transition(
    int id,
    ErasureState target,
    ErasureRecipe recipe, {
    required bool userAttested,
    required ErasureState expectedState,
  }) async {
    if (!userAttested) throw StateError('Conferma esplicita necessaria.');
    await database.transaction(() async {
      final job = await (database.select(database.erasureJobs)
            ..where((t) => t.id.equals(id)))
          .getSingle();
      if (isProtectedAccountDomain(job.domain) || hasAnomalousRepeatedHost(job.domain)) {
        throw StateError('Account protetto o dominio anomalo.');
      }
      if (job.domain != recipe.domain || job.recipeVersion != recipe.version) {
        throw StateError('Procedura cambiata: riesamina il sito.');
      }
      final current = ErasureState.values.byName(job.state);
      if (current != expectedState || !canTransition(current, target)) {
        throw StateError('Transizione non consentita.');
      }
      final now = _clock().toUtc();
      // Indicative reminder, never evidence of a finished deletion.
      DateTime? due;
      if (target == ErasureState.waitingProvider && recipe.waitDays != null) {
        due = now.add(Duration(days: recipe.waitDays!));
      } else if (target == ErasureState.privacyPending) {
        final nextMonth = DateTime.utc(now.year, now.month + 1, 1);
        final lastDay = DateTime.utc(now.year, now.month + 2, 0).day;
        due = DateTime.utc(nextMonth.year, nextMonth.month,
            now.day > lastDay ? lastDay : now.day);
      }
      await (database.update(database.erasureJobs)
            ..where((t) => t.id.equals(id)))
          .write(ErasureJobsCompanion(
        state: Value(target.name),
        updatedAt: Value(now),
        dueAt: Value(due),
      ));
      await database.into(database.erasureEvents).insert(
            ErasureEventsCompanion.insert(
              jobId: id,
              state: target.name,
              createdAt: now,
            ),
          );
    });
  }

  Future<List<ErasureEvent>> history(int id) =>
      (database.select(database.erasureEvents)
            ..where((t) => t.jobId.equals(id))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();

  // Removes the local record only, not the external account or request.
  Future<void> forget(int id) async {
    await (database.delete(database.erasureJobs)
          ..where((t) => t.id.equals(id)))
        .go();
  }
}
