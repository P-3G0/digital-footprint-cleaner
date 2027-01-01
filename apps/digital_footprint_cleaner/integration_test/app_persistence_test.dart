import 'dart:io';
import 'package:drift/native.dart';
import 'package:drift_sqflite/drift_sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:digital_footprint_cleaner/main.dart';
import 'package:digital_footprint_cleaner/data/erasure_repository.dart';
import 'package:flutter/material.dart' show SizedBox;
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/gmail_scan_coordinator.dart';
import 'package:digital_footprint_cleaner/data/gmail_scan_position_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('encrypted Gmail position survives store recreation and remains mailbox-specific', (tester) async {
    final first = SecureGmailScanPositionStore();
    const email = 'ci-resume@example.invalid';
    const another = 'ci-other@example.invalid';
    await first.clear(email);
    await first.clear(another);
    try {
      await first.write(email, const GmailScanPosition(beforeEpochSeconds: 1000,
        processed: 500, nextPageToken: 'synthetic-page-token'));
      final reopened = SecureGmailScanPositionStore();
      final position = await reopened.read(email);
      expect(position?.processed, 500);
      expect(position?.beforeEpochSeconds, 1000);
      expect(position?.nextPageToken, 'synthetic-page-token');
      expect(await reopened.read(another), isNull);
    } finally {
      await first.clear(email);
      await first.clear(another);
    }
  });

  testWidgets('Android platform SQLite reads and updates an existing FFI database', (tester) async {
    final temp = await getTemporaryDirectory();
    final directory = await temp.createTemp('dfc-driver-test-');
    final path = '${directory.path}/legacy.sqlite';
    final prior = AppDatabase(NativeDatabase(File(path)));
    try {
      final oldRepo = DriftAccountFindingRepository(prior);
      await oldRepo.add(AccountFinding(
        serviceName: 'Existing service', primaryDomain: 'existing.example',
        category: 'Test', confidence: 0.9,
        status: FindingStatus.confirmed,
        evidence: const [AccountEvidence(type: EvidenceType.senderDomain, description: 'Existing evidence')],
      ));
      await prior.customStatement("INSERT INTO account_findings (service_name, primary_domain, category, confidence, status) VALUES ('Legacy incompatible', 'legacy-unknown.example', 'Test', 0.6, 'unknown_status')");
      await prior.customStatement("INSERT INTO account_evidence_entries (finding_id, type, description, semantic_category) SELECT id, 'unknown_evidence', 'Legacy evidence', 'unknown_semantic' FROM account_findings WHERE primary_domain = 'legacy-unknown.example'");
    } finally {
      await prior.close();
    }
    final platform = AppDatabase(SqfliteQueryExecutor(path: path, singleInstance: false));
    try {
      final repo = DriftAccountFindingRepository(platform);
      final before = await repo.getAll();
      final existing = before.firstWhere((f) => f.primaryDomain == 'existing.example');
      final recovered = before.firstWhere((f) => f.primaryDomain == 'legacy-unknown.example');
      expect(recovered.status, FindingStatus.legacyReview);
      expect(recovered.evidence.single.type, EvidenceType.legacyUnknown);
      expect(recovered.evidence.single.semanticCategory, MessageSemanticCategory.legacyUnknown);
      expect(existing.status, FindingStatus.confirmed);
      expect(existing.evidence.single.description, 'Existing evidence');
      expect(await repo.saveScanFindings(List.generate(173, (i) => AccountFinding(
        serviceName: 'Service $i', primaryDomain: 'service$i.example',
        category: 'Test', confidence: 0.7, evidence: const [],
      ))), 173);
      final saved = await repo.getAll();
      expect(saved, hasLength(175));
      expect(saved.where((item) => item.primaryDomain.startsWith('service') &&
          item.status == FindingStatus.needsReview), hasLength(173));
      final original = await platform.customSelect("SELECT status FROM account_findings WHERE primary_domain = 'legacy-unknown.example'").getSingle();
      expect(original.read<String>('status'), 'unknown_status');
    } finally {
      await platform.close();
      await directory.delete(recursive: true);
    }
  });

  testWidgets('exposes the Smart Eraser entry and local queue on Android',
      (WidgetTester tester) async {
    final database = AppDatabase.defaults();
    try {
      final repository = DriftAccountFindingRepository(database);
      for (final name in ['Alpha', 'Beta']) {
        await repository.add(AccountFinding(
          serviceName: name,
          primaryDomain: 'batch-${name.toLowerCase()}.example',
          category: 'Integration test',
          confidence: 0.9,
          status: FindingStatus.eraseRequested,
          evidence: const [],
        ));
      }
      await tester.pumpWidget(DigitalFootprintCleanerApp(repository: repository));
      await tester.pumpAndSettle();
      expect(find.text('SMART ERASER · v0.4.3'), findsOneWidget);
      expect(find.text('Entra nell’app'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Elimina account'));
      await tester.tap(find.text('Elimina account'));
      await tester.pumpAndSettle();
      expect(find.text('Account da eliminare'), findsOneWidget);
      expect(find.text('Seleziona tutti'), findsNothing);
      expect(find.text('2 da eliminare'), findsOneWidget);
      await tester.tap(find.text('Avvia eliminazione (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conferma e avvia'));
      // SQLite runs in a background isolate on Android. A settled animation
      // does not imply the database transaction has completed.
      final queue = find.text('Coda di cancellazione');
      final failure = find.text('Non è stato possibile avviare le procedure. Riprova.');
      final reloadFailure = find.text('Impossibile caricare il catalogo o la coda locale.');
      for (var attempt = 0; attempt < 100 && queue.evaluate().isEmpty; attempt++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(failure, findsNothing, reason: 'Batch transaction failed');
        expect(reloadFailure, findsNothing, reason: 'Queue reload failed');
      }
      expect(queue, findsOneWidget);
      await tester.pumpAndSettle();
      final jobs = await ErasureRepository(database).list();
      expect(jobs.where((j) => j.domain.startsWith('batch-')), hasLength(2));
      expect(jobs.every((j) => j.state == 'prepared'), isTrue);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await database.close();
    }
  });


  testWidgets('persists findings across Android database reopen',
      (WidgetTester tester) async {
    final firstDatabase = AppDatabase.defaults();
    final firstRepository = DriftAccountFindingRepository(firstDatabase);

    await firstRepository.add(
      AccountFinding(
        serviceName: 'Android persistence check',
        primaryDomain: 'android-persistence-check.example',
        category: 'Integration test',
        confidence: 0.95,
        status: FindingStatus.kept,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.manual,
            description: 'Record written on Android device storage',
            observedValue: 'android-persistence-check.example',
          ),
        ],
      ),
    );
    await firstDatabase.close();

    final reopenedDatabase = AppDatabase.defaults();
    try {
      final findings =
          await DriftAccountFindingRepository(reopenedDatabase).getAll();
      final persisted = findings.where(
        (finding) =>
            finding.primaryDomain == 'android-persistence-check.example',
      );

      expect(persisted, hasLength(1));
      expect(persisted.single.serviceName, 'Android persistence check');
      expect(persisted.single.confidence, 0.95);
      expect(persisted.single.status, FindingStatus.kept);
      expect(persisted.single.evidence, hasLength(1));
      expect(
        persisted.single.evidence.single.observedValue,
        'android-persistence-check.example',
      );
    } finally {
      await reopenedDatabase.close();
    }
  });
}
