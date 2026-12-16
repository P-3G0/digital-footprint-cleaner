import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'persists findings across Android database reopen',
    (WidgetTester tester) async {
      print('DFC_PERSISTENCE: opening first database');
      final firstDatabase = AppDatabase.defaults();
      print('DFC_PERSISTENCE: first database constructed');
      final firstRepository = DriftAccountFindingRepository(firstDatabase);

      try {
        print('DFC_PERSISTENCE: probing database with SELECT 1');
        final probeRows = await firstDatabase.customSelect('SELECT 1 AS probe').get();
        expect(probeRows.single.read<int>('probe'), 1);
        print('DFC_PERSISTENCE: SELECT 1 completed');
        print('DFC_PERSISTENCE: starting write transaction');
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
        print('DFC_PERSISTENCE: write transaction completed');
      } finally {
        print('DFC_PERSISTENCE: closing first database');
        await firstDatabase.close();
        print('DFC_PERSISTENCE: first database closed');
      }

      print('DFC_PERSISTENCE: reopening database');
      final reopenedDatabase = AppDatabase.defaults();
      print('DFC_PERSISTENCE: reopened database constructed');
      try {
        print('DFC_PERSISTENCE: reading persisted findings');
        final findings =
            await DriftAccountFindingRepository(reopenedDatabase).getAll();
        print('DFC_PERSISTENCE: persisted findings read');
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
        print('DFC_PERSISTENCE: closing reopened database');
        await reopenedDatabase.close();
        print('DFC_PERSISTENCE: reopened database closed');
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
