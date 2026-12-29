import 'package:digital_footprint_cleaner/main.dart';
import 'package:digital_footprint_cleaner/data/erasure_repository.dart';
import 'package:flutter/material.dart' show SizedBox;
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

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
          evidence: const [],
        ));
      }
      await tester.pumpWidget(DigitalFootprintCleanerApp(repository: repository));
      await tester.pumpAndSettle();
      expect(find.text('SMART ERASER · v0.3.2'), findsOneWidget);
      expect(find.text('Entra nell’app'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Elimina account'));
      await tester.tap(find.text('Elimina account'));
      await tester.pumpAndSettle();
      expect(find.text('Account da eliminare'), findsOneWidget);
      await tester.tap(find.text('Seleziona tutti'));
      await tester.pumpAndSettle();
      expect(find.text('2 selezionati'), findsOneWidget);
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
