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
      final firstDatabase = AppDatabase.defaults();
      final firstRepository = DriftAccountFindingRepository(firstDatabase);

      try {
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
      } finally {
        await firstDatabase.close();
      }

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
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
