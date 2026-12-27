import 'package:drift/drift.dart';

import '../domain/smart_eraser/erasure.dart';
import 'app_database.dart';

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
    final alias = normalizeAccountLabel(label);
    return database.transaction(() async {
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
