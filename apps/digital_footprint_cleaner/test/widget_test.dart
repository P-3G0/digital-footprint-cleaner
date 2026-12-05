import 'package:digital_footprint_cleaner/main.dart';
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show Key;
import 'package:flutter/material.dart' show Scrollable;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows dashboard and navigation destinations',
      (WidgetTester tester) async {
    await tester.pumpWidget(DigitalFootprintCleanerApp(repository: createDemoAccountFindingRepository()));

    expect(find.text('Panoramica'), findsNWidgets(2));
    expect(find.text('Account individuati'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Inizia in sicurezza'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Inizia in sicurezza'), findsOneWidget);

    await tester.tap(find.text('Scansione'));
    await tester.pumpAndSettle();

    expect(find.text('Scansione email'), findsOneWidget);
    expect(
      find.text(
        'La connessione Gmail e la scansione saranno aggiunte dopo '
        'la verifica tecnica del flusso OAuth su ogni piattaforma.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('allows reviewing and changing account finding decisions',
      (WidgetTester tester) async {
    await tester.pumpWidget(DigitalFootprintCleanerApp(repository: createDemoAccountFindingRepository()));

    await tester.tap(find.text('Account').last);
    await tester.pumpAndSettle();

    expect(find.text('Servizi individuati'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Dropbox'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Dropbox'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Spotify'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final confirmButton = find.text('Conferma').first;
    await tester.ensureVisible(confirmButton);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();
    expect(find.text('Confermato'), findsOneWidget);

    final undoButton = find.text('Annulla decisione').first;
    await tester.ensureVisible(undoButton);
    await tester.tap(undoButton);
    await tester.pumpAndSettle();
    expect(find.text('Da verificare'), findsNWidgets(2));

    final dismissButton = find.text('Escludi').last;
    await tester.ensureVisible(dismissButton);
    await tester.tap(dismissButton);
    await tester.pumpAndSettle();
    expect(find.text('Escluso'), findsOneWidget);

    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, 1200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Esclusi'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Dropbox'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Dropbox'), findsOneWidget);
    expect(find.text('Spotify'), findsNothing);

    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, 1200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Da verificare').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Spotify'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('Dropbox'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('account-search-field')),
      'dominio-che-non-esiste.test',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Nessun servizio corrisponde ai filtri selezionati.'),
      findsOneWidget,
    );
  });

  testWidgets('reviews findings through the persistent Drift repository',
      (WidgetTester tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftAccountFindingRepository(database);

    await repository.add(
      AccountFinding(
        serviceName: 'Spotify',
        primaryDomain: 'spotify.com',
        category: 'Streaming',
        confidence: 0.8,
        evidence: const [
          AccountEvidence(
            type: EvidenceType.senderDomain,
            description: 'Mittente corrispondente',
            observedValue: 'spotify.com',
          ),
        ],
      ),
    );

    await tester.pumpWidget(DigitalFootprintCleanerApp(repository: repository));
    await tester.tap(find.text('Account').last);
    await tester.pumpAndSettle();

    expect(find.text('Spotify'), findsOneWidget);
    final confirmButton = find.text('Conferma');
    await tester.ensureVisible(confirmButton);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    final storedFindings = await repository.getAll();
    expect(storedFindings, hasLength(1));
    expect(storedFindings.single.status, FindingStatus.confirmed);
    expect(storedFindings.single.evidence, hasLength(1));
  });

}
