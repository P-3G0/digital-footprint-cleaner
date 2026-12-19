// Standalone diagnostic entrypoint. This is built only for a synthetic CI
// emulator, never as the distributed APK. It exercises the real app database
// and repository without the integration_test VM service / widget-test driver.
import 'dart:async';

import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:flutter/widgets.dart';

Future<T> _stage<T>(String name, Future<T> Function() action) async {
  debugPrint('DFC_ANDROID_PERSISTENCE_STAGE: $name START');
  final result = await action().timeout(
    const Duration(seconds: 120),
    onTimeout: () => throw TimeoutException(name),
  );
  debugPrint('DFC_ANDROID_PERSISTENCE_STAGE: $name OK');
  return result;
}

void _require(bool condition, String detail) {
  if (!condition) throw StateError(detail);
}

Future<void> _probe() async {
  // Synthetic domain unique to this run: do not clear any existing database.
  final domain = 'android-probe-${DateTime.now().microsecondsSinceEpoch}.example';
  final first = AppDatabase.defaults();
  final repository = DriftAccountFindingRepository(first);
  final rows = await _stage('SELECT 1', () =>
      first.customSelect('SELECT 1 AS probe').get());
  _require(rows.single.read<int>('probe') == 1, 'Unexpected SQL probe result');

  await _stage('insert finding with source evidence', () => repository.add(
        AccountFinding(
          serviceName: 'Synthetic Android persistence probe',
          primaryDomain: domain,
          category: 'Integration test',
          confidence: 0.95,
          evidence: [
            AccountEvidence(
              type: EvidenceType.browserHistory,
              description: 'Synthetic history evidence',
              observedValue: domain,
            ),
            AccountEvidence(
              type: EvidenceType.publicWeb,
              description: 'Synthetic web evidence',
              observedValue: domain,
            ),
          ],
        ),
      ));

  final stored = await _stage('read inserted finding', repository.getAll);
  final inserted = stored.singleWhere((item) => item.primaryDomain == domain);
  await _stage('persist user decision', () => repository.updateStatus(
        inserted, FindingStatus.kept,
      ));
  await _stage('persist pending removal', () => repository.add(
        AccountFinding(serviceName: 'Synthetic removal probe',
          primaryDomain: 'pending-$domain', category: 'Integration test',
          confidence: 0.5, evidence: const [],
          status: FindingStatus.removalPending),
      ));
  await _stage('close database', first.close);

  final reopened = AppDatabase.defaults();
  final recovered = await _stage(
    'read after reopening database',
    DriftAccountFindingRepository(reopened).getAll,
  );
  final finding = recovered.singleWhere((item) => item.primaryDomain == domain);
  _require(finding.serviceName == 'Synthetic Android persistence probe', 'Name not persisted');
  _require(finding.confidence == 0.95, 'Confidence not persisted');
  _require(finding.status == FindingStatus.kept, 'Keep decision not persisted');
  _require(recovered.singleWhere((item) => item.primaryDomain == 'pending-$domain').status == FindingStatus.removalPending, 'Pending removal not persisted');
  _require(finding.evidence.length == 2, 'Evidence count not persisted');
  _require(
    finding.evidence.map((item) => item.type).toSet().containsAll([
      EvidenceType.browserHistory,
      EvidenceType.publicWeb,
    ]),
    'Source evidence types not persisted',
  );
  _require(finding.evidence.every((item) => item.observedValue == domain), 'Evidence value not persisted');
  await _stage('close reopened database', reopened.close);
  debugPrint('DFC_ANDROID_PERSISTENCE_PASS');
}

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    runApp(const SizedBox.shrink());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_probe().catchError((Object error, StackTrace stack) {
        debugPrint('DFC_ANDROID_PERSISTENCE_FAIL: $error');
      }));
    });
  }, (error, stack) {
    // All values in this diagnostic build are synthetic.
    debugPrint('DFC_ANDROID_PERSISTENCE_FAIL: $error');
  });
}
