import 'dart:async';

import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Future<T> _boundedStage<T>(String stage, Future<T> operation) {
  return operation.timeout(
    const Duration(seconds: 45),
    onTimeout: () => throw TimeoutException('DFC_STAGE_TIMEOUT: $stage'),
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'persists findings across Android database reopen',
    (WidgetTester tester) async {
      // Render an initial frame so the live integration binding is initialized.
      await tester.pumpWidget(const SizedBox.shrink());
      print('DFC_PERSISTENCE: constructing first database');
      final firstDatabase = AppDatabase.defaults();
      final firstRepository = DriftAccountFindingRepository(firstDatabase);

      try {
        print('DFC_PERSISTENCE: probing database with SELECT 1');
        final probeRows = await _boundedStage(
          'first database SELECT 1',
          firstDatabase.customSelect('SELECT 1 AS probe').get(),
        );
        expect(probeRows.single.read<int>('probe'), 1);

        print('DFC_PERSISTENCE: starting repository add');
        await _boundedStage(
          'repository add transaction',
          firstRepository.add(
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
          ),
        );
        print('DFC_PERSISTENCE: repository add completed');
      } finally {
        print('DFC_PERSISTENCE: closing first database');
        await _boundedStage('first database close', firstDatabase.close());
      }

      print('DFC_PERSISTENCE: reopening database');
      final reopenedDatabase = AppDatabase.defaults();
      try {
        final findings = await _boundedStage(
          'read findings after reopen',
          DriftAccountFindingRepository(reopenedDatabase).getAll(),
        );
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
        await _boundedStage('reopened database close', reopenedDatabase.close());
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
