import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/data/erasure_repository.dart';
import 'package:digital_footprint_cleaner/domain/smart_eraser/erasure.dart';
import 'package:digital_footprint_cleaner/domain/smart_eraser/erasure_mail_monitor.dart';
import 'package:digital_footprint_cleaner/presentation/smart_eraser/erasure_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Gmail reply hints appear without asserting or changing deletion state', (tester) async {
    tester.view.physicalSize = const Size(540, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final date = DateTime.utc(2026, 12, 30);
    final repo = ErasureRepository(db, clock: () => date);
    final recipe = (await loadErasureCatalog()).firstWhere((r) => r.domain == 'spotify.com');
    await DriftAccountFindingRepository(db).add(AccountFinding(
      serviceName: 'Spotify', primaryDomain: 'spotify.com', category: 'Test',
      confidence: 0.9, status: FindingStatus.eraseRequested, evidence: const []));
    await repo.prepare(recipe, 'test', ownershipConfirmed: true, impactAcknowledged: true);
    Map<String, DateTime>? checked;
    await tester.pumpWidget(MaterialApp(home: ErasurePage(
      repository: repo, initialQueue: true,
      monitorMail: (targets) async {
        checked = targets;
        return ErasureMailReport(hints: [
          ErasureMailHint('spotify.com', EmailSignal.completion, date.add(const Duration(hours: 1))),
        ], checkedMessages: 1, partial: false);
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerca risposte in Gmail'));
    await tester.pumpAndSettle();
    expect(checked, {'spotify.com': date});
    expect(find.textContaining('Possibile conferma di cancellazione'), findsOneWidget);
    expect((await repo.list()).single.state, ErasureState.prepared.name);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
