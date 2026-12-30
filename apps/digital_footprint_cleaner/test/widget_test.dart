import 'dart:async';
import 'package:digital_footprint_cleaner/domain/gmail_scan_coordinator.dart';
import 'dart:ui' show Size;
import 'package:digital_footprint_cleaner/main.dart';
import 'package:digital_footprint_cleaner/presentation/smart_eraser/erasure_page.dart';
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
  expect(find.text('Entra nell’app'), findsNothing);
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows dashboard and navigation destinations',
      (WidgetTester tester) async {
    await _enterApp(tester, createDemoAccountFindingRepository());

    expect(find.text('Panoramica'), findsNWidgets(2));
    expect(find.text('Account probabili'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('I miei servizi'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('I miei servizi'), findsOneWidget);

    await tester.tap(find.text('Scansione'));
    await tester.pumpAndSettle();

    expect(find.text('Verifica identità Google'), findsOneWidget);
    expect(find.byKey(const Key('google-mailbox-email-field')), findsOneWidget);
    expect(find.byKey(const Key('google-identity-verify-button')), findsOneWidget);
  });

  testWidgets('keeps scan page state when switching tabs', (tester) async {
    await _enterApp(tester, createDemoAccountFindingRepository());
    await tester.tap(find.text('Scansione'));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('google-mailbox-email-field'));
    final original = tester.element(field);
    await tester.tap(find.text('Panoramica').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scansione'));
    await tester.pumpAndSettle();
    expect(tester.element(field), same(original));
  });

  testWidgets('allows reviewing and changing account finding decisions',
      (WidgetTester tester) async {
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
    expect(find.text('Confermato'), findsOneWidget);

    final undoButton = find.text('Annulla decisione').first;
    await tester.ensureVisible(undoButton);
    await tester.tap(undoButton);
    await tester.pumpAndSettle();
    expect(find.text('Da verificare'), findsAtLeastNWidgets(2));

    final dismissButton = find.text('Non è mio / escludi').last;
    await tester.ensureVisible(dismissButton);
    await tester.tap(dismissButton);
    await tester.pumpAndSettle();
    expect(find.text('Escluso'), findsOneWidget);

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

    await tester.tap(find.widgetWithText(ChoiceChip, 'Esclusi'));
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
    expect(find.text('Elimina account'), findsOneWidget);
    final eraserButton = find.byKey(const Key('dashboard-open-smart-eraser'));
    expect(eraserButton, findsOneWidget);
    await tester.tap(eraserButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final eraserPage = find.byType(ErasurePage);
    expect(eraserPage, findsOneWidget);
    expect(
      find.descendant(of: eraserPage, matching: find.text('Smart Eraser')),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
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
          onScanGmail: (_, onProgress) async {
            onProgress?.call(const GmailScanProgress(scannedMessageCount: 400, distinctDomainCount: 12));
            throw StateError('Sensitive details must never be shown');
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
    expect(find.textContaining('L’accesso è limitato alla lettura'), findsOneWidget);

    final scanButton = find.byKey(const Key('gmail-sender-scan-button'));
    await tester.ensureVisible(scanButton);
    await tester.tap(scanButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avvia scansione'));
    await tester.pumpAndSettle();
    expect(find.textContaining('scan_validation_or_storage'), findsOneWidget);
    expect(find.textContaining('Email analizzate: 400'), findsOneWidget);
    expect(find.text('Scansione Gmail in corso…'), findsNothing);
    expect(find.textContaining('Sensitive details'), findsNothing);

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

  testWidgets('pause is available only during scan and changes to resume after saving',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final identity = VerifiedMailboxIdentity.fromValidatedProviderClaims(
      requestedEmail: 'owner@example.com', provider: 'google',
      subject: 'verified-subject', providerEmail: 'owner@example.com',
      providerEmailVerified: true,
    );
    final response = Completer<GmailScanResult?>();
    var pauseCalls = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ScanPage(
      onVerify: (_) async => identity,
      onAuthorizeGmail: (_) async => const GmailAuthorizationGrant(
        email: 'owner@example.com', grantedScopes: [gmailReadOnlyScope],
      ),
      onScanGmail: (_, progress) {
        progress?.call(const GmailScanProgress(scannedMessageCount: 100,
          distinctDomainCount: 2, lotNumber: 1));
        return response.future;
      },
      onPauseScan: () async {
        pauseCalls++;
        response.complete(const GmailScanResult(scannedMessageCount: 100,
          matchedFindings: [], newFindingsCount: 2, truncated: true, paused: true));
      },
    ))));
    await tester.enterText(find.byKey(const Key('google-mailbox-email-field')), 'owner@example.com');
    final verify = find.byKey(const Key('google-identity-verify-button'));
    await tester.ensureVisible(verify);
    await tester.tap(verify);
    await tester.pumpAndSettle();
    final authorize = find.byKey(const Key('gmail-readonly-authorize-button'));
    await tester.ensureVisible(authorize);
    await tester.tap(authorize);
    await tester.pumpAndSettle();
    final pause = find.byKey(const Key('gmail-pause-scan-button'));
    expect(pause, findsNothing);
    final scan = find.byKey(const Key('gmail-sender-scan-button'));
    await tester.ensureVisible(scan);
    await tester.tap(scan);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avvia scansione'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(pause);
    expect(pause, findsOneWidget);
    await tester.tap(pause);
    await tester.pumpAndSettle();
    expect(pauseCalls, 1);
    expect(pause, findsNothing);
    expect(find.text('Riprendi scansione Gmail'), findsOneWidget);
    expect(find.textContaining('Scansione in pausa: 100'), findsOneWidget);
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