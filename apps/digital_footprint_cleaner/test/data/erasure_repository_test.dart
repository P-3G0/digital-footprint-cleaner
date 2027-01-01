import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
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

  test('unknown legacy status cannot enter deletion queue before explicit review', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final findings = DriftAccountFindingRepository(db);
    final erasure = ErasureRepository(db);
    final catalog = await loadErasureCatalog();
    await db.customSelect('SELECT 1').get();
    await db.customStatement("INSERT INTO account_findings (service_name, primary_domain, category, confidence, status) VALUES ('Legacy', 'legacy.example', 'Test', 0.8, 'unknown_status')");
    final legacy = (await findings.getAll()).single;
    expect(legacy.status, FindingStatus.legacyReview);
    await expectLater(erasure.prepareFindings([legacy], catalog,
      ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    expect(await erasure.list(), isEmpty);
    await findings.updateStatus(legacy, FindingStatus.confirmed);
    await expectLater(erasure.prepareFindings(await findings.getAll(), catalog,
      ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    await findings.decideService(legacy, FindingStatus.eraseRequested);
    expect(await erasure.prepareFindings(await findings.getAll(), catalog,
      ownershipConfirmed: true, impactAcknowledged: true), hasLength(1));
  });

  test('batch uses stored findings without aliases, skips duplicates and rejects exclusions', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final findings = DriftAccountFindingRepository(db);
    final erasure = ErasureRepository(db);
    final catalog = await loadErasureCatalog();
    for (final domain in ['spotify.com', 'unknown.example', 'excluded.example']) {
      await findings.add(AccountFinding(
        serviceName: domain, primaryDomain: domain, category: 'Test',
        confidence: 0.9, evidence: const [],
        status: domain == 'excluded.example' ? FindingStatus.dismissed : FindingStatus.eraseRequested,
      ));
    }
    final all = await findings.getAll();
    final selected = all.where((f) => f.status != FindingStatus.dismissed).toList();
    await expectLater(erasure.prepareFindings(selected, catalog,
        ownershipConfirmed: false, impactAcknowledged: true), throwsStateError);
    await expectLater(erasure.prepareFindings(all, catalog,
        ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    expect(await erasure.list(), isEmpty);
    final ids = await erasure.prepareFindings(selected, catalog,
        ownershipConfirmed: true, impactAcknowledged: true);
    expect(ids, hasLength(2));
    final jobs = await erasure.list();
    expect(jobs.map((j) => j.domain), containsAll(['spotify.com', 'unknown.example']));
    expect(jobs.every((j) => j.state == ErasureState.prepared.name), isTrue);
    expect(jobs.firstWhere((j) => j.domain == 'unknown.example').recipeVersion, 0);
    expect(await erasure.prepareFindings(selected, catalog,
        ownershipConfirmed: true, impactAcknowledged: true), isEmpty);
  });

  test('rejects weak and protected findings even if caller forges strong evidence', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final findings = DriftAccountFindingRepository(db);
    final erasure = ErasureRepository(db);
    final catalog = await loadErasureCatalog();
    await findings.add(AccountFinding(
      serviceName: 'Weak', primaryDomain: 'weak.example', category: 'Test',
      confidence: 0.9, evidence: const [],
    ));
    await findings.add(AccountFinding(
      serviceName: 'Google', primaryDomain: 'google.com', category: 'Test',
      confidence: 0.9, evidence: const [], status: FindingStatus.confirmed,
    ));
    await findings.add(AccountFinding(
      serviceName: 'Strong', primaryDomain: 'strong.example', category: 'Test',
      confidence: 0.6, evidence: const [
        AccountEvidence(type: EvidenceType.messagePattern, description: 'Registration',
          semanticCategory: MessageSemanticCategory.accountLifecycle),
      ],
    ));
    final rows = await findings.getAll();
    final weak = rows.firstWhere((f) => f.primaryDomain == 'weak.example');
    final forged = weak.copyWith(status: FindingStatus.eraseRequested, evidence: const [
      AccountEvidence(type: EvidenceType.messagePattern, description: 'Forged',
        semanticCategory: MessageSemanticCategory.accountLifecycle),
    ]);
    final google = rows.firstWhere((f) => f.primaryDomain == 'google.com');
    final strong = rows.firstWhere((f) => f.primaryDomain == 'strong.example');
    await expectLater(erasure.prepareFindings([strong], catalog,
      ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    await findings.decideService(strong, FindingStatus.eraseRequested);
    for (final invalid in [forged, google]) {
      await expectLater(erasure.prepareFindings([strong, invalid], catalog,
        ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
      expect(await erasure.list(), isEmpty);
    }
    await expectLater(erasure.prepare(ErasureRecipe.unlisted('gmail.com', 'Gmail'),
      'mine', ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    expect(await erasure.prepareFindings([strong], catalog,
      ownershipConfirmed: true, impactAcknowledged: true), hasLength(1));
    await findings.decideService(weak, FindingStatus.eraseRequested);
    expect(await erasure.prepareFindings(await findings.getAll().then(
      (all) => all.where((f) => f.primaryDomain == 'weak.example').toList()), catalog,
      ownershipConfirmed: true, impactAcknowledged: true), hasLength(1));
  });


  test('recognized Experteer aliases create one canonical official procedure', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final findings = DriftAccountFindingRepository(db);
    final erasure = ErasureRepository(db);
    for (final domain in ['reply.experteer.it', 'email.experteer.com']) {
      await findings.add(AccountFinding(
        serviceName: domain, primaryDomain: domain, category: 'Test',
        confidence: 0.9, evidence: const [], status: FindingStatus.confirmed,
      ));
    }
    await expectLater(erasure.prepareFindings(await findings.getAll(), await loadErasureCatalog(),
        ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    await findings.decideService((await findings.getAll()).first, FindingStatus.eraseRequested);
    expect((await findings.getAll()).every((f) => f.status == FindingStatus.eraseRequested), isTrue);
    final ids = await erasure.prepareFindings(await findings.getAll(), await loadErasureCatalog(),
        ownershipConfirmed: true, impactAcknowledged: true);
    expect(ids, hasLength(1));
    final job = (await erasure.list()).single;
    expect(job.domain, 'experteer.it');
    expect(job.recipeVersion, 1);
    expect(job.state, ErasureState.prepared.name);
  });

  test('an anomalous repeated host cannot be queued even after a legacy confirmation', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final findings = DriftAccountFindingRepository(db);
    final erasure = ErasureRepository(db);
    await findings.add(AccountFinding(
      serviceName: 'Anomalous host', primaryDomain: 'random1.random1.random1.example',
      category: 'Test', confidence: 0.9, status: FindingStatus.eraseRequested, evidence: const [],
    ));
    await expectLater(erasure.prepareFindings(await findings.getAll(), await loadErasureCatalog(),
        ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    expect(await erasure.list(), isEmpty);
  });
  test('changing a service decision blocks existing jobs and new preparation without deleting history', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final findings = DriftAccountFindingRepository(db);
    final erasure = ErasureRepository(db);
    final catalog = await loadErasureCatalog();
    await findings.add(AccountFinding(serviceName: 'Experteer',
      primaryDomain: 'reply.experteer.it', category: 'Test',
      confidence: 0.8, evidence: const []));
    final item = (await findings.getAll()).single;
    await findings.decideService(item, FindingStatus.eraseRequested);
    await findings.saveScanFindings([AccountFinding(serviceName: 'Experteer',
      primaryDomain: 'email.experteer.com', category: 'Test',
      confidence: 0.8, evidence: const [])]);
    expect(await erasure.hasCurrentErasureDecision('experteer.it'), isTrue);
    final ids = await erasure.prepareFindings(await findings.getAll(), catalog,
        ownershipConfirmed: true, impactAcknowledged: true);
    expect(ids, hasLength(1));
    await findings.decideService(item, FindingStatus.kept);
    expect((await findings.getAll()).every((f) => f.status == FindingStatus.kept), isTrue);
    expect(await erasure.hasCurrentErasureDecision('experteer.it'), isFalse);
    await expectLater(erasure.prepareFindings([item], catalog,
      ownershipConfirmed: true, impactAcknowledged: true), throwsStateError);
    expect(await erasure.list(), hasLength(1));
    await findings.decideService(item, FindingStatus.notMine);
    expect(await erasure.hasCurrentErasureDecision('experteer.it'), isFalse);
    expect((await findings.getAll()).every((f) => f.status == FindingStatus.notMine), isTrue);
  });
}
