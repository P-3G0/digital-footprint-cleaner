import 'dart:ui' show Size;
import 'package:digital_footprint_cleaner/main.dart';
import 'package:digital_footprint_cleaner/data/android_gmail_authorization_provider.dart';
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/mailbox_identity.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show Key;
import 'package:flutter/material.dart' show ChoiceChip, MaterialApp, Scaffold, Scrollable;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';

Future<void> _enterApp(WidgetTester tester, AccountFindingRepository repository) async {
  await tester.pumpWidget(DigitalFootprintCleanerApp(repository: repository));
  await tester.tap(find.text('Entra nell’app'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows dashboard and navigation destinations',
      (WidgetTester tester) async {
    await _enterApp(tester, createDemoAccountFindingRepository());

    expect(find.text('Panoramica'), findsNWidgets(2));
    expect(find.text('Servizi individuati'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Continua'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Continua'), findsOneWidget);

    await tester.tap(find.text('Scansione'));
    await tester.pumpAndSettle();

    expect(find.text('Verifica identità Google'), findsOneWidget);
    expect(find.byKey(const Key('google-mailbox-email-field')), findsOneWidget);
    expect(find.byKey(const Key('google-identity-verify-button')), findsOneWidget);
  });

  testWidgets('allows reviewing and changing account finding decisions',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _enterApp(tester, createDemoAccountFindingRepository());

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

    final confirmButton = find.text('È un mio account').first;
    await tester.ensureVisible(confirmButton);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();
    expect(find.text('Mio account'), findsOneWidget);

    final undoButton = find.text('Rimetti da verificare').first;
    await tester.ensureVisible(undoButton);
    await tester.tap(undoButton);
    await tester.pumpAndSettle();
    expect(find.text('Da verificare'), findsWidgets);

    final dismissButton = find.text('Non mi riguarda').last;
    await tester.ensureVisible(dismissButton);
    await tester.tap(dismissButton);
    await tester.pumpAndSettle();
    expect(find.text('Non pertinente'), findsOneWidget);

    // Torna in cima prima di cambiare filtro: i chip appartengono
    // all'intestazione della lista e non vanno cercati tramite scroll
    // quando la vista è già filtrata su un singolo risultato.
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, 1200),
    );
    await tester.pumpAndSettle();

    final reviewFilter =
        find.widgetWithText(ChoiceChip, 'Da verificare');
    await tester.tap(reviewFilter);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(reviewFilter).selected, isTrue);
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('Dropbox'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Non pertinenti'));
    await tester.pumpAndSettle();
    expect(find.text('Dropbox'), findsOneWidget);
    expect(find.text('Spotify'), findsNothing);

    await tester.ensureVisible(
      find.byKey(const Key('account-search-field')),
    );
    await tester.pumpAndSettle();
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
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await _enterApp(tester, repository);
    await tester.tap(find.text('Account').last);
    await tester.pumpAndSettle();

    expect(find.text('Spotify'), findsOneWidget);
    final confirmButton = find.text('È un mio account');
    await tester.ensureVisible(confirmButton);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    final storedFindings = await repository.getAll();
    expect(storedFindings, hasLength(1));
    expect(storedFindings.single.status, FindingStatus.confirmed);
    expect(storedFindings.single.evidence, hasLength(1));
    final directRoute = find.byKey(const Key('open-provider-removal-route'));
    await tester.ensureVisible(directRoute);
    expect(directRoute, findsOneWidget);
    expect(find.text('Apri procedura di eliminazione account'), findsOneWidget);
    expect((await repository.getAll()).single.status, FindingStatus.confirmed);

    final deletion = find.byKey(const Key('request-account-deletion'));
    await tester.ensureVisible(deletion);
    await tester.tap(deletion);
    await tester.pumpAndSettle();
    expect(find.text('Richiesta a Spotify'), findsOneWidget);
    expect(find.byKey(const Key('deletion-request-recipient')), findsOneWidget);
    await tester.tap(find.text('Apri bozza email'));
    await tester.pumpAndSettle();
    expect(find.text('Inserisci un solo indirizzo email valido del servizio.'), findsOneWidget);
    await tester.tap(find.text('Chiudi'));
    await tester.pumpAndSettle();
    expect((await repository.getAll()).single.status, FindingStatus.confirmed);

  });


  testWidgets('shows verified Google identity without granting Gmail access',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final identity = VerifiedMailboxIdentity.fromValidatedProviderClaims(
      requestedEmail: 'owner@example.com',
      provider: 'google',
      subject: 'verified-subject',
      providerEmail: 'owner@example.com',
      providerEmailVerified: true,
    );
    var disconnectCalls = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ScanPage(
          onVerify: (email) async {
            expect(email, 'owner@example.com');
            return identity;
          },
          onDisconnect: () async {
            disconnectCalls++;
          },
        ),
      ),
    ));

    await tester.enterText(
      find.byKey(const Key('google-mailbox-email-field')),
      'owner@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('google-mailbox-email-field')),
      'owner@example.com',
    );
    final verifyButton = find.byKey(const Key('google-identity-verify-button'));
    await tester.ensureVisible(verifyButton);
    await tester.tap(verifyButton);
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(find.text('Identità verificata'), findsOneWidget);
    expect(find.text('owner@example.com'), findsNWidgets(2));
    expect(find.textContaining('L’accesso Gmail e la scansione richiederanno'),
        findsOneWidget);

    final disconnectButton =
        find.byKey(const Key('google-identity-disconnect-button'));
    await tester.ensureVisible(disconnectButton);
    await tester.tap(disconnectButton);
    await tester.pumpAndSettle();
    expect(disconnectCalls, 1);
    expect(find.text('Identità verificata'), findsNothing);
  });


  testWidgets('requests Gmail authorization only after explicit user action',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final identity = VerifiedMailboxIdentity.fromValidatedProviderClaims(
      requestedEmail: 'owner@example.com',
      provider: 'google',
      subject: 'verified-subject',
      providerEmail: 'owner@example.com',
      providerEmailVerified: true,
    );
    var authorizationCalls = 0;
    var disconnectCalls = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ScanPage(
          onVerify: (_) async => identity,
          onAuthorizeGmail: (email) async {
            authorizationCalls++;
            expect(email, 'owner@example.com');
            return const GmailAuthorizationGrant(
              email: 'owner@example.com',
              grantedScopes: [gmailReadOnlyScope],
            );
          },
          onDisconnect: () async {
            disconnectCalls++;
          },
        ),
      ),
    ));

    await tester.enterText(
      find.byKey(const Key('google-mailbox-email-field')),
      'owner@example.com',
    );
    final verifyButton = find.byKey(const Key('google-identity-verify-button'));
    await tester.ensureVisible(verifyButton);
    await tester.tap(verifyButton);
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(find.text('Identità verificata'), findsOneWidget);
    expect(authorizationCalls, 0);
    expect(find.byKey(const Key('gmail-readonly-authorize-button')), findsOneWidget);

    final authorizeButton = find.byKey(const Key('gmail-readonly-authorize-button'));
    await tester.tap(authorizeButton);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(authorizationCalls, 1);
    await tester.pumpAndSettle();
    expect(find.text('Consenso Gmail verificato'), findsOneWidget);
    expect(find.textContaining('Il token non viene salvato'), findsOneWidget);
    expect(find.textContaining('Nessuna email è stata letta'), findsOneWidget);
    expect(find.textContaining('nessuna email è stata letta'), findsOneWidget);

    final disconnectButton =
        find.byKey(const Key('google-identity-disconnect-button'));
    await tester.ensureVisible(disconnectButton);
    await tester.tap(disconnectButton);
    await tester.pumpAndSettle();

    expect(disconnectCalls, 1);
    expect(find.text('Identità verificata'), findsNothing);
    expect(find.text('Consenso Gmail verificato'), findsNothing);
    expect(find.byKey(const Key('gmail-readonly-authorize-button')), findsNothing);
    expect(
      find.textContaining('Il consenso eventualmente concesso a Google non è stato revocato.'),
      findsOneWidget,
    );
  });

  testWidgets('shows a safe diagnostic code for Google platform failures',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ScanPage(
          onVerify: (_) async => throw PlatformException(
            code: 'no_credential',
            message: 'Sensitive provider details must not be shown',
          ),
        ),
      ),
    ));

    await tester.enterText(
      find.byKey(const Key('google-mailbox-email-field')),
      'owner@example.com',
    );
    await tester.tap(find.byKey(const Key('google-identity-verify-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('codice: no_credential'), findsOneWidget);
    expect(find.textContaining('Sensitive provider details'), findsNothing);
  });
}