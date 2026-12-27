import 'package:digital_footprint_cleaner/data/app_database.dart';
import 'package:digital_footprint_cleaner/data/erasure_repository.dart';
import 'package:digital_footprint_cleaner/domain/smart_eraser/erasure.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('consent, idempotency, aliases, evidence and local deletion', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ErasureRepository(db, clock: () => DateTime.utc(2027, 1, 31));
    final recipe = (await loadErasureCatalog()).firstWhere((r) => r.domain == 'duolingo.com');
    await expectLater(repo.prepare(recipe, 'one', ownershipConfirmed: false,
        impactAcknowledged: true), throwsStateError);
    final id = await repo.prepare(recipe, 'one', ownershipConfirmed: true, impactAcknowledged: true);
    expect(await repo.prepare(recipe, ' ONE ', ownershipConfirmed: true,
        impactAcknowledged: true), id);
    final other = await repo.prepare(recipe, 'two', ownershipConfirmed: true,
        impactAcknowledged: true);
    expect(other, isNot(id));
    await expectLater(repo.transition(id, ErasureState.reportedErased, recipe,
        userAttested: true, expectedState: ErasureState.prepared), throwsStateError);
    await repo.transition(id, ErasureState.awaitingEmail, recipe,
        userAttested: true, expectedState: ErasureState.prepared);
    await expectLater(repo.transition(id, ErasureState.waitingProvider, recipe,
        userAttested: true, expectedState: ErasureState.prepared), throwsStateError);
    await repo.transition(id, ErasureState.privacyPending, recipe,
        userAttested: true, expectedState: ErasureState.awaitingEmail);
    final updated = (await repo.list()).firstWhere((j) => j.id == id);
    expect(updated.dueAt!.day, 28);
    expect(updated.dueAt!.month, 2);
    expect(await repo.history(id), hasLength(3));
    await repo.forget(id);
    expect(await repo.history(id), isEmpty);
    expect(await repo.list(), hasLength(1));
  });
}
