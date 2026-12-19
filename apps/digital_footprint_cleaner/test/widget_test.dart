import 'dart:ui' show Size;
import 'package:digital_footprint_cleaner/main.dart';
import 'package:digital_footprint_cleaner/data/android_gmail_authorization_provider.dart';
import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/data/app_database.dart' hide AccountFinding;
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/mailbox_identity.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show Key;
import 'package:flutter/material.dart' show ChoiceChip, MaterialApp, Scaffold;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

Future<void> _enterApp(WidgetTester tester, AccountFindingRepository repository) async {
  await tester.pumpWidget(DigitalFootprintCleanerApp(repository: repository));
  await tester.tap(find.text('Entra nell’app'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tools open only official destinations and navigate to discovery', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final opened = <Uri>[];
    var scanOpened = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PrivacyPage(
      onOpenScan: () => scanOpened = true,
      linkLauncher: (uri, mode) async { opened.add(uri); return true; },
    ))));
    for (final entry in [
      ('google-connections-tool', 'https://myaccount.google.com/linkedapps'),
      ('newsletter-tool', 'https://mail.google.com/'),
    ]) {
      final button = find.byKey(Key(entry.$1));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(opened.last.toString(), entry.$2);
    }
    final discovery = find.byKey(const Key('public-discovery-tool'));
    await tester.ensureVisible(discovery);
    await tester.tap(discovery);
    await tester.pumpAndSettle();
    expect(scanOpened, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile dashboard metrics actually navigate to the correct filters',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _enterApp(tester, createDemoAccountFindingRepository());
    expect(tester.takeException(), isNull, reason: 'dashboard iniziale');
    expect(find.text('Panoramica'), findsOneWidget);
    final tile = find.text('Da eliminare');
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'filtro da eliminare');
    final pending = find.widgetWithText(ChoiceChip, 'Da eliminare');
    expect(tester.widget<ChoiceChip>(pending).selected, isTrue);
    expect(find.text('Spotify'), findsNothing);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dashboard-open-accounts')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'lista da decidere');
    final review = find.widgetWithText(ChoiceChip, 'Da decidere');
    expect(tester.widget<ChoiceChip>(review).selected, isTrue);
    expect(find.text('Spotify'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dashboard-open-scan')));
    await tester.pumpAndSettle();
    expect(find.text('Verifica identità Google'), findsOneWidget);
    expect(find.byKey(const Key('google-mailbox-email-field')), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'pagina scansione');
  });

  testWidgets('MANTIENI persists and hides the item, with an explicit undo path',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = createDemoAccountFindingRepository();
    final spotify = (await repository.getAll()).firstWhere((f) => f.primaryDomain == 'spotify.com');
    final dropbox = (await repository.getAll()).firstWhere((f) => f.primaryDomain == 'dropbox.com');
    // Previous "confirmed" means recognized, not deliberately kept.
    await repository.updateStatus(spotify, FindingStatus.confirmed);
    await _enterApp(tester, repository);
    await tester.tap(find.text('Account').last);
    await tester.pumpAndSettle();
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('Riconosciuto · da decidere'), findsOneWidget);
    final keep = find.byKey(Key('keep-${spotify.id}'));
    await tester.ensureVisible(keep);
    await tester.tap(keep);
    await tester.pumpAndSettle();
    expect((await repository.getAll()).firstWhere((f) => f.id == spotify.id).status, FindingStatus.kept);
    expect(find.text('Spotify'), findsNothing);
    expect(find.text('Dropbox'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Mantenuti'));
    await tester.pumpAndSettle();
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('Dropbox'), findsNothing);
    await tester.tap(find.text('Rimetti da decidere'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Da decidere'));
    await tester.pumpAndSettle();
    expect(find.text('Spotify'), findsOneWidget);
    final dismiss = find.text('Non è un mio account').last;
    await tester.ensureVisible(dismiss);
    await tester.tap(dismiss);
    await tester.pumpAndSettle();
    expect((await repository.getAll()).firstWhere((f) => f.id == dropbox.id).status, FindingStatus.dismissed);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Non pertinenti'));
    await tester.pumpAndSettle();
    expect(find.text('Dropbox'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('account-search-field')), 'nessun-dominio.test');
    await tester.pumpAndSettle();
    expect(find.text('Nessun servizio corrisponde alla ricerca.'), findsOneWidget);
  });

  testWidgets('ELIMINA launches the provider and never reports removal just for opening a link',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftAccountFindingRepository(database);
    await repository.add(AccountFinding(
      serviceName: 'Spotify', primaryDomain: 'spotify.com', category: 'Streaming',
      confidence: 0.8, evidence: const [],
    ));
    final urls = <Uri>[];
    final modes = <LaunchMode>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AccountsPage(
      repository: repository,
      linkLauncher: (uri, mode) async {
        urls.add(uri);
        modes.add(mode);
        return mode == LaunchMode.platformDefault;
      },
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ELIMINA'));
    await tester.pumpAndSettle();
    expect(find.text('Elimina Spotify'), findsOneWidget);
    expect((await repository.getAll()).single.status, FindingStatus.removalPending);
    final directRoute = find.byKey(const Key('open-provider-removal-route'));
    await tester.ensureVisible(directRoute);
    await tester.tap(directRoute);
    await tester.pumpAndSettle();
    expect(urls.map((uri) => uri.toString()).toList(), [
      'https://www.spotify.com/account/close/',
      'https://www.spotify.com/account/close/',
    ]);
    expect(modes, [LaunchMode.externalApplication, LaunchMode.platformDefault]);
    expect(find.text('Pagina aperta. Completa la procedura sul sito, poi torna qui.'), findsOneWidget);
    expect((await repository.getAll()).single.status, FindingStatus.removalPending);
    expect(find.byKey(const Key('request-account-deletion')), findsNothing);
    await tester.tap(find.text('Completerò dopo'));
    await tester.pumpAndSettle();
    expect(find.text('Completa eliminazione'), findsOneWidget);
    await tester.tap(find.text('Completa eliminazione'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ho eliminato l’account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confermo la rimozione'));
    await tester.pumpAndSettle();
    expect((await repository.getAll()).single.status, FindingStatus.deletionConfirmed);
    expect(find.text('Spotify'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Rimossi (dich.)'));
    await tester.pumpAndSettle();
    expect(find.text('Spotify'), findsOneWidget);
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