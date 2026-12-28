import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:url_launcher/url_launcher.dart';

import 'data/account_finding_repository.dart';
import 'data/erasure_repository.dart';
import 'presentation/smart_eraser/erasure_page.dart';
import 'presentation/presentation_logo.dart';
import 'data/app_database.dart' hide AccountFinding;
import 'domain/account_finding.dart';
import 'domain/mailbox_identity.dart';
import 'data/google_identity_runtime.dart';
import 'data/android_gmail_authorization_provider.dart';
import 'data/google_oidc_id_token_verifier.dart';
import 'domain/google_mailbox_linker.dart';
import 'domain/account_classifier.dart';
import 'domain/initial_service_catalog.dart';
import 'domain/gmail_scan_coordinator.dart';
import 'data/android_gmail_sender_metadata_scanner.dart';

class _DfcPalette {
  static const nightBlue = Color(0xFF071329);
  static const blue = Color(0xFF087BFA);
  static const cardBlue = Color(0xFF10294A);
  static const cyan = Color(0xFF00E5F5);
  static const violet = Color(0xFF5427E8);
  static const magenta = Color(0xFFD000E8);
  static const paleLavender = Color(0xFFD9E8FF);
  static const nearWhite = Color(0xFFF4FAFF);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final database = AppDatabase.defaults();
  runApp(
    DigitalFootprintCleanerApp(
      repository: DriftAccountFindingRepository(database),
    ),
  );
}

class DigitalFootprintCleanerApp extends StatelessWidget {
  const DigitalFootprintCleanerApp({
    required this.repository,
    super.key,
  });

  final AccountFindingRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Digital Footprint Cleaner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: _DfcPalette.violet,
          onPrimary: _DfcPalette.nearWhite,
          secondary: _DfcPalette.cyan,
          onSecondary: _DfcPalette.nightBlue,
          tertiary: _DfcPalette.magenta,
          onTertiary: _DfcPalette.nightBlue,
          error: _DfcPalette.paleLavender,
          onError: _DfcPalette.nightBlue,
          surface: _DfcPalette.cardBlue,
          onSurface: _DfcPalette.nearWhite,
          surfaceContainerHighest: _DfcPalette.cardBlue,
          onSurfaceVariant: _DfcPalette.paleLavender,
          outline: _DfcPalette.magenta,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: _DfcPalette.nightBlue,
        appBarTheme: const AppBarTheme(
          backgroundColor: _DfcPalette.nightBlue,
          foregroundColor: _DfcPalette.nearWhite,
          elevation: 0,
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: _DfcPalette.nightBlue,
          indicatorColor: _DfcPalette.violet,
        ),
        navigationRailTheme: const NavigationRailThemeData(
          backgroundColor: _DfcPalette.nightBlue,
          indicatorColor: _DfcPalette.violet,
        ),
        cardTheme: const CardThemeData(
          color: _DfcPalette.cardBlue,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
        ),
        dividerColor: _DfcPalette.violet,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _DfcPalette.nightBlue,
          labelStyle: const TextStyle(color: _DfcPalette.paleLavender),
          prefixIconColor: _DfcPalette.cyan,
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: _DfcPalette.violet, width: 1.6),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: _DfcPalette.violet),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _DfcPalette.violet,
            foregroundColor: _DfcPalette.nearWhite,
            disabledBackgroundColor: _DfcPalette.magenta,
            disabledForegroundColor: _DfcPalette.paleLavender,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: _DfcPalette.paleLavender,
            side: const BorderSide(color: _DfcPalette.violet),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: _DfcPalette.cyan),
        ),
        chipTheme: const ChipThemeData(
          backgroundColor: _DfcPalette.blue,
          selectedColor: _DfcPalette.violet,
          side: BorderSide(color: _DfcPalette.violet),
          labelStyle: TextStyle(color: _DfcPalette.nearWhite),
          secondaryLabelStyle: TextStyle(color: _DfcPalette.nearWhite),
        ),
      ),
      home: AppIntroPage(repository: repository),
    );
  }
}

class AppIntroPage extends StatefulWidget {
  const AppIntroPage({required this.repository, super.key});

  final AccountFindingRepository repository;

  @override
  State<AppIntroPage> createState() => _AppIntroPageState();
}

class _AppIntroPageState extends State<AppIntroPage> {
  bool _entered = false;

  @override
  Widget build(BuildContext context) {
    if (_entered) return HomeShell(repository: widget.repository);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_DfcPalette.nightBlue, _DfcPalette.violet, _DfcPalette.blue, _DfcPalette.nightBlue],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: _DfcPalette.cardBlue,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: _DfcPalette.magenta),
                        boxShadow: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: 0.12),
                            blurRadius: 36,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Image.memory(
                        base64Decode(presentationLogoBase64.replaceAll(RegExp(r'\s'), '')),
                        width: 190,
                        height: 190,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.shield_moon_outlined,
                          size: 120,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 34),
                    Text(
                      'DIGITAL FOOTPRINT CLEANER',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Riprendi il controllo della tua identità digitale.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: _DfcPalette.paleLavender,
                      ),
                    ),
                    const SizedBox(height: 42),
                    SizedBox(
                      width: 240,
                      child: FilledButton.icon(
                        onPressed: () => setState(() => _entered = true),
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Entra nell’app'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 17),
                          backgroundColor: colors.primary,
                          foregroundColor: _DfcPalette.nightBlue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'SMART ERASER · v0.2.0',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _DfcPalette.cyan,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({required this.repository, super.key});

  final AccountFindingRepository repository;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  late final List<Widget> _pages;
  late final googleIdentityLinker = GoogleIdentityRuntime.createForCurrentPlatform();
  late final gmailAuthorization = GoogleIdentityRuntime.createGmailAuthorizationForCurrentPlatform();
  late final GmailScanCoordinator? gmailScanCoordinator = gmailAuthorization == null
      ? null
      : GmailScanCoordinator(
          scanner: AndroidGmailSenderMetadataScanner(gmailAuthorization!),
          classifier: const AccountClassifier(catalog: initialServiceCatalog),
          repository: widget.repository,
        );

  void _openSmartEraser() {
    final repository = widget.repository;
    if (repository is! DriftAccountFindingRepository) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ErasurePage(repository: ErasureRepository(repository.database)),
    ));
  }

  @override
  void initState() {
    super.initState();
    _pages = [
      DashboardPage(
        key: UniqueKey(),
        repository: widget.repository,
        onOpenAccounts: () => setState(() => _selectedIndex = 1),
        onOpenScan: () => setState(() => _selectedIndex = 2),
        onOpenSmartEraser: widget.repository is DriftAccountFindingRepository
            ? _openSmartEraser
            : null,
      ),
      AccountsPage(repository: widget.repository),
      ScanPage(
        onVerify: googleIdentityLinker == null
            ? null
            : (email) => googleIdentityLinker!.link(requestedEmail: email),
        onDisconnect: googleIdentityLinker == null
            ? null
            : () => googleIdentityLinker!.disconnect(),
        onAuthorizeGmail: gmailAuthorization == null
            ? null
            : (email) => gmailAuthorization!.authorizeReadOnly(expectedEmail: email),
        onRevokeGmail: gmailAuthorization == null
            ? null
            : (email) => gmailAuthorization!.revokeAccess(email: email),
        onScanGmail: gmailScanCoordinator == null
            ? null
            : (email, onProgress) async {
                final result = await gmailScanCoordinator!.scan(
                  verifiedEmail: email,
                  onProgress: onProgress,
                );
                if (result != null && mounted) {
                  setState(() {
                    _pages[1] = AccountsPage(
                      key: UniqueKey(),
                      repository: widget.repository,
                      scanResult: result,
                    );
                    _selectedIndex = 1;
                  });
                }
                return result;
              },
      ),
      const PrivacyPage(),
    ];
  }

  static const _titles = <String>[
    'Panoramica',
    'Account trovati',
    'Scansione',
    'Privacy',
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                const Icon(Icons.shield_outlined),
                const SizedBox(width: 10),
                Text(_titles[_selectedIndex]),
              ],
            ),
            backgroundColor: _DfcPalette.nightBlue,
            actions: [
              if (widget.repository is DriftAccountFindingRepository)
                IconButton(
                  tooltip: 'Smart Eraser',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _openSmartEraser,
                ),
            ],
          ),
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedIndex = index),
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      label: Text('Panoramica'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.language),
                      label: Text('Account'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.manage_search),
                      label: Text('Scansione'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.lock_outline),
                      label: Text('Privacy'),
                    ),
                  ],
                ),
              if (wide) const VerticalDivider(width: 1),
              Expanded(child: _pages[_selectedIndex]),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedIndex = index),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.language),
                      label: 'Account',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.manage_search),
                      label: 'Scansione',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.lock_outline),
                      label: 'Privacy',
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    required this.repository,
    required this.onOpenAccounts,
    required this.onOpenScan,
    this.onOpenSmartEraser,
    super.key,
  });

  final AccountFindingRepository repository;
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenScan;
  final VoidCallback? onOpenSmartEraser;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<List<AccountFinding>> _findingsFuture;

  @override
  void initState() {
    super.initState();
    _findingsFuture = widget.repository.getAll();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AccountFinding>>(
      future: _findingsFuture,
      builder: (context, snapshot) {
        final findings = snapshot.data ?? const <AccountFinding>[];
        final review = findings.where((f) => f.status == FindingStatus.needsReview).length;
        final confirmed = findings.where((f) => f.status == FindingStatus.confirmed).length;
        final excluded = findings.where((f) => f.status == FindingStatus.dismissed).length;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (widget.onOpenSmartEraser != null) ...[
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: _DfcPalette.cyan, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.delete_sweep_outlined,
                              color: _DfcPalette.cyan, size: 30),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text('Smart Eraser',
                                style: Theme.of(context).textTheme.headlineSmall),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Versione 0.2.0 · modalità assistita',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: _DfcPalette.cyan,
                              )),
                      const SizedBox(height: 8),
                      const Text(
                        'Prepara le richieste di cancellazione, consulta le procedure '
                        'ufficiali dei servizi e segui lo stato delle operazioni.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        key: const Key('dashboard-open-smart-eraser'),
                        onPressed: widget.onOpenSmartEraser,
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Apri Smart Eraser'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            Text(
              'La tua impronta digitale, sotto controllo.',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Qui trovi lo stato delle verifiche e puoi riprendere da dove eri rimasto.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                MetricCard(
                  title: 'Servizi individuati',
                  value: loading ? '…' : '${findings.length}',
                  icon: Icons.language,
                  iconColor: _DfcPalette.cyan,
                  note: 'Indizi raccolti dalle fonti collegate',
                ),
                MetricCard(
                  title: 'Da verificare',
                  value: loading ? '…' : '$review',
                  icon: Icons.fact_check_outlined,
                  iconColor: _DfcPalette.magenta,
                  note: 'Richiedono una tua decisione',
                ),
                MetricCard(
                  title: 'Confermati',
                  value: loading ? '…' : '$confirmed',
                  icon: Icons.verified_outlined,
                  iconColor: _DfcPalette.blue,
                  note: '$excluded esclusi',
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Continua', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text(
                      'Controlla i servizi individuati oppure avvia una nuova scansione Gmail. '
                      'La scansione parte solo dopo il tuo consenso esplicito.',
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const Key('dashboard-open-accounts'),
                          onPressed: widget.onOpenAccounts,
                          icon: const Icon(Icons.language),
                          label: const Text('Rivedi account'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('dashboard-open-scan'),
                          onPressed: widget.onOpenScan,
                          icon: const Icon(Icons.manage_search),
                          label: const Text('Nuova scansione'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.privacy_tip_outlined, color: _DfcPalette.cyan),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Privacy: durante la scansione l’app legge localmente mittenti e link nei messaggi '
                        'per individuare servizi. Testi, URL completi e token non vengono inviati al backend. '
                        'La scansione non rimuove account dai servizi esterni.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (snapshot.hasError)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Non è stato possibile caricare il riepilogo locale.'),
              ),
          ],
        );
      },
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.iconColor,
    required this.note,
    super.key,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color iconColor;
  final String note;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 28, color: iconColor),
              const SizedBox(height: 14),
              Text(value,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      )),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(note, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class AccountsPage extends StatefulWidget {
  const AccountsPage({
    required this.repository,
    this.scanResult,
    super.key,
  });

  final AccountFindingRepository repository;
  final GmailScanResult? scanResult;

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  String _searchQuery = '';
  FindingStatus? _statusFilter;
  List<AccountFinding> _findings = [];
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadFindings();
  }

  Future<void> _loadFindings() async {
    try {
      final findings = await widget.repository.getAll();
      if (!mounted) return;
      setState(() {
        _findings = findings;
        _isLoading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Impossibile caricare i dati locali.';
      });
    }
  }

  Future<void> _updateStatus(AccountFinding finding, FindingStatus status) async {
    try {
      await widget.repository.updateStatus(finding, status);
      await _loadFindings();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = 'Impossibile aggiornare la decisione.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleFindings = _findings.asMap().entries.where((entry) {
      final finding = entry.value;
      final matchesStatus =
          _statusFilter == null || finding.status == _statusFilter;
      final query = _searchQuery.trim().toLowerCase();
      final matchesQuery = query.isEmpty ||
          finding.serviceName.toLowerCase().contains(query) ||
          finding.primaryDomain.toLowerCase().contains(query);
      return matchesStatus && matchesQuery;
    }).toList();

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Servizi individuati', style: Theme.of(context).textTheme.headlineSmall),
        if (widget.scanResult case final result?)
          Card(
            margin: const EdgeInsets.only(top: 12, bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle_outline, color: _DfcPalette.cyan),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Scansione completata',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Email analizzate: ${result.scannedMessageCount}'),
                  Text('Servizi riconosciuti: ${result.recognizedServiceCount}'),
                  Text('Domini da verificare: ${result.unclassifiedDomainCount}'),
                  Text('Nuovi elementi aggiunti: ${result.newFindingsCount}'),
                  if (result.truncated) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Limite raggiunto: sono stati analizzati al massimo 500 messaggi. '
                      'I risultati mostrati si riferiscono a questo campione, non necessariamente a tutta la casella.',
                      style: TextStyle(color: _DfcPalette.cyan),
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Sono mostrati qui sotto i servizi riconosciuti e i domini che richiedono una verifica.',
                    ),
                  ],
                ],
              ),
            ),
          ),
        if (_loadError != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_loadError!),
            ),
          ),
        const SizedBox(height: 6),
        const Text(
          'I risultati sono salvati localmente su questo dispositivo. '
          'Conferma un servizio se riconosci di averlo utilizzato; escludilo '
          'se l’indizio non ti riguarda. Nessuna delle due azioni modifica '
          'l’account sul sito esterno o cancella email.',
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('account-search-field'),
          decoration: const InputDecoration(
            labelText: 'Cerca servizio o dominio',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
          onChanged: (value) => setState(() => _searchQuery = value),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Tutti'),
              selected: _statusFilter == null,
              onSelected: (_) => setState(() => _statusFilter = null),
            ),
            ChoiceChip(
              label: const Text('Da verificare'),
              selected: _statusFilter == FindingStatus.needsReview,
              onSelected: (_) =>
                  setState(() => _statusFilter = FindingStatus.needsReview),
            ),
            ChoiceChip(
              label: const Text('Confermati'),
              selected: _statusFilter == FindingStatus.confirmed,
              onSelected: (_) =>
                  setState(() => _statusFilter = FindingStatus.confirmed),
            ),
            ChoiceChip(
              label: const Text('Esclusi'),
              selected: _statusFilter == FindingStatus.dismissed,
              onSelected: (_) =>
                  setState(() => _statusFilter = FindingStatus.dismissed),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_findings.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Nessun risultato ancora. La funzione di scansione Gmail è in fase di sviluppo.'),
          ))
        else if (visibleFindings.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Nessun servizio corrisponde ai filtri selezionati.'),
          )),
        for (final entry in visibleFindings)
          _AccountFindingCard(
            finding: entry.value,
            onConfirm: () => _updateStatus(entry.value, FindingStatus.confirmed),
            onDismiss: () => _updateStatus(entry.value, FindingStatus.dismissed),
            onReset: () => _updateStatus(entry.value, FindingStatus.needsReview),
            onErase: widget.repository is DriftAccountFindingRepository
                ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => ErasurePage(
                      repository: ErasureRepository(
                        (widget.repository as DriftAccountFindingRepository).database,
                      ),
                      initialDomain: entry.value.primaryDomain,
                    ),
                  ))
                : null,
          ),
      ],
    );
  }
}

class _AccountFindingCard extends StatelessWidget {
  const _AccountFindingCard({
    required this.finding,
    required this.onConfirm,
    required this.onDismiss,
    required this.onReset,
    this.onErase,
  });

  final AccountFinding finding;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;
  final VoidCallback onReset;
  final VoidCallback? onErase;

  Future<void> _openPublicSearch(BuildContext context) async {
    final query = '${finding.serviceName} ${finding.primaryDomain} account help privacy';
    final uri = Uri.https('www.google.com', '/search', {'q': query});
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossibile aprire il browser.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ricerca web non disponibile su questo dispositivo.')),
        );
      }
    }
  }

  Future<void> _openDeletionSearch(BuildContext context) async {
    final query = '${finding.serviceName} ${finding.primaryDomain} delete account official';
    final uri = Uri.https('www.google.com', '/search', {'q': query});
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossibile aprire il browser.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ricerca web non disponibile su questo dispositivo.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (finding.status) {
      FindingStatus.needsReview => 'Da verificare',
      FindingStatus.confirmed => 'Confermato',
      FindingStatus.dismissed => 'Escluso',
    };
    final statusColor = switch (finding.status) {
      FindingStatus.needsReview => _DfcPalette.cyan,
      FindingStatus.confirmed => _DfcPalette.cyan,
      FindingStatus.dismissed => _DfcPalette.paleLavender,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(finding.serviceName,
                  style: Theme.of(context).textTheme.titleLarge)),
              Chip(label: Text(statusLabel), side: BorderSide(color: statusColor)),
            ]),
            Text('${finding.category} · ${finding.primaryDomain}'),
            const SizedBox(height: 8),
            Text('Forza indicativa dell’indizio: ${(finding.confidence * 100).round()}%'),
            const SizedBox(height: 8),
            Text('Evidenze: ${finding.evidence.length}'),
            for (final evidence in finding.evidence)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• ${evidence.description}'),
              ),
            const SizedBox(height: 12),
            Text(
              'Conferma: sposta il servizio in “Confermati”. '
              'Escludi: lo sposta in “Esclusi” e lo toglie dai servizi da verificare.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _DfcPalette.paleLavender,
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              if (finding.status != FindingStatus.confirmed)
                OutlinedButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(Icons.check),
                  label: const Text('Conferma'),
                ),
              if (finding.status != FindingStatus.dismissed)
                OutlinedButton.icon(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close),
                  label: const Text('Escludi'),
                ),
              if (finding.status != FindingStatus.needsReview)
                TextButton(onPressed: onReset, child: const Text('Annulla decisione')),
              OutlinedButton.icon(
                onPressed: () => _openPublicSearch(context),
                icon: const Icon(Icons.travel_explore),
                label: const Text('Ricerca web'),
              ),
              TextButton.icon(
                onPressed: onErase ?? () => _openDeletionSearch(context),
                icon: const Icon(Icons.delete_outline),
                label: Text(onErase != null ? 'ELIMINA · Smart Eraser' : 'Come eliminare account'),
              ),
            ]),
            const SizedBox(height: 6),
            Text(
              'La ricerca apre il browser e usa solo nome e dominio del servizio, non il tuo indirizzo email. '
              'I risultati web sono indizi: verifica sempre che il sito sia quello ufficiale. '
              'Nessun account viene eliminato automaticamente.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _DfcPalette.paleLavender,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class ScanPage extends StatefulWidget {
  const ScanPage({
    this.onVerify,
    this.onDisconnect,
    this.onAuthorizeGmail,
    this.onRevokeGmail,
    this.onScanGmail,
    super.key,
  });

  /// Identity-only OIDC verification. This does not grant Gmail API access.
  final Future<VerifiedMailboxIdentity> Function(String email)? onVerify;
  final Future<void> Function()? onDisconnect;
  final Future<GmailAuthorizationGrant?> Function(String email)? onAuthorizeGmail;
  final Future<void> Function(String email)? onRevokeGmail;
  final Future<GmailScanResult?> Function(String email, GmailScanProgressCallback? onProgress)? onScanGmail;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _emailController = TextEditingController();
  VerifiedMailboxIdentity? _identity;
  bool _isBusy = false;
  String? _message;
  bool _isError = false;
  GmailAuthorizationGrant? _gmailGrant;
  GmailScanResult? _scanResult;
  GmailScanProgress? _scanProgress;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _verifyIdentity() async {
    final verify = widget.onVerify;
    if (verify == null || _isBusy) return;
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _message = 'Inserisci prima l’indirizzo Gmail da verificare.';
        _isError = true;
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _message = 'Attendi la verifica tramite Google…';
      _isError = false;
      _identity = null;
      _gmailGrant = null;
    });

    try {
      final identity = await verify(email);
      if (!mounted) return;
      setState(() {
        _identity = identity;
        _message = 'Identità Google verificata. La casella Gmail non è ancora autorizzata alla lettura.';
        _isError = false;
      });
    } on MailboxOwnershipException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = switch (error.failure) {
          MailboxOwnershipFailure.missingRequestedEmail =>
            'Inserisci un indirizzo email valido.',
          MailboxOwnershipFailure.emailMismatch =>
            'L’account Google selezionato non corrisponde all’indirizzo inserito.',
          MailboxOwnershipFailure.providerEmailNotVerified =>
            'Google non ha confermato che questo indirizzo email è verificato.',
          _ => 'Non è stato possibile verificare la titolarità dell’indirizzo.',
        };
        _isError = true;
      });
    } on MailboxAuthenticationException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = switch (error.failure) {
          MailboxAuthenticationFailure.cancelled =>
            'Accesso Google annullato. Nessun dato della casella è stato acquisito.',
          MailboxAuthenticationFailure.missingIdentityToken =>
            'Google non ha restituito il token di identità. Riprova.',
          MailboxAuthenticationFailure.identityEmailMismatch =>
            'L’indirizzo restituito da Google non corrisponde a quello inserito.',
        };
        _isError = true;
      });
    } on GoogleIdTokenVerificationException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = 'Google ha risposto, ma la verifica del token non è riuscita '
            '(controllo: ${error.failure.name}). Nessun dato della casella è stato acquisito.';
        _isError = true;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      const safeCodes = <String>{
        'cancelled', 'no_credential', 'credential_error',
        'credential_manager_initial_cancelled',
        'credential_manager_initial_error',
        'google_sign_in_fallback_cancelled',
        'google_sign_in_fallback_no_credential',
        'google_sign_in_fallback_error',
        'invalid_arguments', 'invalid_configuration', 'already_in_progress',
        'unexpected_credential', 'missing_identity_token',
        'invalid_identity_response',
      };
      final code = safeCodes.contains(error.code) ? error.code : 'platform_error';
      setState(() {
        _message = 'Problema durante l’accesso Google (codice: $code). '
            'Nessun dato della casella è stato acquisito.';
        _isError = true;
      });
    } on Exception catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Verifica non riuscita per un errore imprevisto. '
            'Nessun dato della casella è stato acquisito.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _authorizeGmail() async {
    final authorize = widget.onAuthorizeGmail;
    final identity = _identity;
    if (authorize == null || identity == null || _isBusy || _gmailGrant != null) {
      return;
    }
    setState(() {
      _isBusy = true;
      _message = 'Attendi la risposta di Google per l’autorizzazione Gmail…';
      _isError = false;
    });
    try {
      final grant = await authorize(identity.email);
      if (!mounted) return;
      setState(() {
        _gmailGrant = grant;
        _message = grant == null
            ? 'Autorizzazione Gmail annullata. Nessuna email è stata letta.'
            : 'Autorizzazione Gmail concessa e account verificato. Nessuna email è stata letta.';
        _isError = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      const safeCodes = <String>{
        'scope_not_granted',
        'account_mismatch',
        'authorization_unavailable',
        'authorization_failed',
        'authorization_launch_failed',
        'authorization_resolution_missing',
        'authorization_state_missing',
        'authorization_result_invalid',
        'missing_access_token',
        'gmail_profile_check_failed',
        'invalid_arguments',
        'already_in_progress',
        'invalid_authorization_response',
      };
      final code = safeCodes.contains(error.code) ? error.code : 'authorization_error';
      setState(() {
        _message = 'Autorizzazione Gmail non completata (codice: $code). Nessuna email è stata letta.';
        _isError = true;
      });
    } on Exception catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Autorizzazione Gmail non completata. Nessuna email è stata letta.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _scanGmail() async {
    final scan = widget.onScanGmail;
    final identity = _identity;
    if (scan == null || identity == null || _gmailGrant == null || _isBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Avviare la scansione Gmail?'),
        content: const Text(
          'La scansione esaminerà al massimo 500 messaggi degli ultimi 365 giorni, in tutta la casella Gmail: posta in arrivo, archivio ed etichette, inclusi Spam e Cestino. '
          'Per ogni messaggio verranno letti mittente, data e parti testuali/HTML necessarie a estrarre i domini dei link. Questa elaborazione avviene sul dispositivo: corpi, oggetti, indirizzi completi e URL non vengono salvati né inviati al backend. '
          'Saranno salvati localmente soltanto i domini aggregati e le relative evidenze. '
          'Google potrebbe chiedere nuovamente il consenso.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Avvia scansione')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _isBusy = true;
      _message = 'Scansione Gmail in corso…';
      _isError = false;
      _scanResult = null;
      _scanProgress = const GmailScanProgress(
        scannedMessageCount: 0,
        distinctDomainCount: 0,
      );
    });
    try {
      final result = await scan(identity.email, (progress) {
        if (mounted) setState(() => _scanProgress = progress);
      });
      if (!mounted) return;
      setState(() {
        _scanResult = result;
        _message = result == null
            ? 'Scansione annullata. Nessun risultato è stato salvato.'
            : 'Scansione completata: ${result.scannedMessageCount} messaggi analizzati, ${result.newFindingsCount} nuovi elementi individuati.';
        _isError = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      final diagnosticCode = RegExp(
        r'gmail_scan_(list|message_metadata)_(network_error|http_[1-5][0-9]{2}(_(rateLimitExceeded|userRateLimitExceeded|quotaExceeded|dailyLimitExceeded|insufficientPermissions|accessNotConfigured|backendError))?)|gmail_scan_unexpected_error',
      );
      const safeCodes = <String>{
        'invalid_arguments',
        'already_in_progress',
        'authorization_failed',
        'authorization_unavailable',
        'authorization_launch_failed',
        'authorization_resolution_missing',
        'authorization_state_missing',
        'authorization_result_invalid',
        'scope_not_granted',
        'missing_access_token',
        'account_mismatch',
        'gmail_scan_failed',
        'gmail_scan_unexpected_error',
      };
      final code = safeCodes.contains(error.code) ||
              diagnosticCode.hasMatch(error.code)
          ? error.code
          : 'scan_error';
      setState(() {
        _message = 'Scansione non completata (codice: $code). Nessun risultato parziale è stato salvato.';
        _isError = true;
      });
    } on Exception catch (_) {
      if (!mounted) return;
      setState(() { _message = 'Scansione non completata. Nessun risultato parziale è stato salvato.'; _isError = true; });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }
  Future<void> _revokeGmailAccess() async {
    final revoke = widget.onRevokeGmail;
    final identity = _identity;
    final grant = _gmailGrant;
    if (revoke == null || identity == null || grant == null || _isBusy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revocare l’accesso Google?'),
        content: const Text(
          'Google revocherà il permesso di lettura Gmail concesso a questa app. '
          'La verifica dell’identità Google è separata e non viene revocata '
          'da questa azione.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Revoca accesso'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isBusy = true;
      _message = 'Revoca delle autorizzazioni Google in corso…';
      _isError = false;
    });
    try {
      await revoke(identity.email);
      if (!mounted) return;
      setState(() {
        _identity = null;
        _gmailGrant = null;
        _emailController.clear();
        _message = 'Autorizzazione Gmail revocata. Per leggere nuovamente Gmail dovrai concedere di nuovo il permesso.';
        _isError = false;
      });
    } on PlatformException catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Google non ha confermato la revoca. Lo stato di autorizzazione non è stato cancellato.';
        _isError = true;
      });
    } on Exception catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Revoca non completata. Riprova più tardi.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _disconnect() async {
    final disconnect = widget.onDisconnect;
    if (disconnect == null || _isBusy) return;
    setState(() {
      _isBusy = true;
      _message = null;
    });
    try {
      await disconnect();
      if (!mounted) return;
      setState(() {
        _identity = null;
        _gmailGrant = null;
        _emailController.clear();
        _message = 'Sessione locale Google scollegata. Il consenso eventualmente concesso a Google non è stato revocato.';
        _isError = false;
      });
    } on Exception catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Non è stato possibile chiudere la sessione Google.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.onVerify != null;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Verifica identità Google',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'Per prima cosa verifichiamo che tu abbia accesso all’indirizzo indicato. '
          'Questa fase usa esclusivamente l’accesso OIDC di Google: non legge email '
          'e non avvia scansioni.',
        ),
        const SizedBox(height: 20),
        TextField(
          key: const Key('google-mailbox-email-field'),
          controller: _emailController,
          enabled: !_isBusy && _identity == null && available,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Indirizzo Gmail da verificare',
            hintText: 'nome@gmail.com',
            prefixIcon: Icon(Icons.email_outlined),
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('google-identity-verify-button'),
          onPressed: !available || _isBusy || _identity != null
              ? null
              : _verifyIdentity,
          icon: _isBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.verified_user_outlined),
          label: Text(_isBusy ? 'Verifica in corso…' : 'Verifica con Google'),
        ),
        if (!available) ...[
          const SizedBox(height: 12),
          const Text(
            'La verifica Google è disponibile al momento soltanto nella build Android configurata. '
            'Nessuna autenticazione è stata avviata.',
          ),
        ],
        if (_message != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _isError ? Icons.error_outline : Icons.info_outline,
                    color: _isError
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_message!)),
                ],
              ),
            ),
          ),
        ],
        if (_identity != null) ...[
          const SizedBox(height: 12),
          if (_gmailGrant == null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Autorizzazione Gmail separata',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    const Text(
                      'Se scegli di continuare, Google chiederà il permesso '
                      'gmail.readonly. Quando avvierai la scansione, l’app leggerà '
                      'mittenti e contenuti testuali/HTML dei messaggi selezionati '
                      'per estrarre localmente i domini dei link. I contenuti e gli '
                      'URL completi restano sul dispositivo: al motore di analisi '
                      'vengono passati soltanto domini e conteggi. L’app non può '
                      'inviare, modificare o cancellare email. La scansione parte '
                      'solo dopo una tua azione esplicita.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('gmail-readonly-authorize-button'),
                      onPressed: _isBusy || widget.onAuthorizeGmail == null
                          ? null
                          : _authorizeGmail,
                      icon: const Icon(Icons.lock_outline),
                      label: const Text('Autorizza lettura Gmail'),
                    ),
                    if (widget.onAuthorizeGmail == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('Autorizzazione disponibile nella build Android configurata.'),
                      ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.verified, color: _DfcPalette.cyan),
                        SizedBox(width: 8),
                        Text('Consenso Gmail verificato'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(_gmailGrant!.email,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    const Text(
                      'Google ha confermato il consenso gmail.readonly e la corrispondenza della casella. '
                      'Il token non viene salvato: nessuna email è stata letta e la scansione non è stata avviata.',
                    ),
                    const SizedBox(height: 10),
                    const SizedBox(height: 12),
                    if (_scanProgress != null && (_isBusy || _isError)) ...[
                      const SizedBox(height: 14),
                      _GmailScanProgressCard(
                        progress: _scanProgress!,
                        failed: _isError,
                      ),
                    ],
                    FilledButton.icon(
                      key: const Key('gmail-sender-scan-button'),
                      onPressed: _isBusy || widget.onScanGmail == null ? null : _scanGmail,
                      icon: const Icon(Icons.manage_search),
                      label: const Text('Avvia scansione Gmail'),
                    ),
                    if (_scanResult != null) ...[
                      const SizedBox(height: 12),
                      Text('Email analizzate: ${_scanResult!.scannedMessageCount}${_scanResult!.truncated ? ' (limite raggiunto)' : ''}'),
                      Text('Servizi riconosciuti: ${_scanResult!.recognizedServiceCount} · Domini da verificare: ${_scanResult!.unclassifiedDomainCount}'),
                      for (final finding in _scanResult!.matchedFindings)
                        ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const Icon(Icons.language), title: Text(finding.serviceName), subtitle: Text(finding.primaryDomain), trailing: Text('${(finding.confidence * 100).round()}%')),
                    ],
                    OutlinedButton.icon(
                      key: const Key('gmail-revoke-access-button'),
                      onPressed: _isBusy || widget.onRevokeGmail == null
                          ? null
                          : _revokeGmailAccess,
                      icon: const Icon(Icons.block_outlined),
                      label: const Text('Revoca autorizzazione Gmail'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.verified, color: _DfcPalette.cyan),
                      SizedBox(width: 8),
                      Text('Identità verificata'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(_identity!.email,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    _gmailGrant == null
                        ? 'Questo conferma soltanto l’identità Google. '
                            'L’accesso Gmail e la scansione richiederanno un’autorizzazione separata.'
                        : 'Identità Google e consenso Gmail sono stati verificati separatamente. '
                            'La scansione non è stata avviata.',
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('google-identity-disconnect-button'),
                    onPressed: _isBusy ? null : _disconnect,
                    icon: const Icon(Icons.logout),
                    label: const Text('Disconnetti Google'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GmailScanProgressCard extends StatelessWidget {
  const _GmailScanProgressCard({required this.progress, this.failed = false});

  final GmailScanProgress progress;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final estimate = progress.estimatedMessageCount;
    final estimateWasExceeded =
        estimate != null && progress.scannedMessageCount > estimate;
    final usableEstimate = estimateWasExceeded ? null : estimate;
    final fraction = usableEstimate == null || usableEstimate <= 0
        ? null
        : (progress.scannedMessageCount / usableEstimate)
            .clamp(0.0, 1.0)
            .toDouble();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.radar, color: colors.secondary),
                const SizedBox(width: 8),
                Text(failed ? 'Scansione interrotta' : 'Scansione in corso',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(usableEstimate == null ? 'In elaborazione' : '${(fraction! * 100).round()}%'),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 9,
                backgroundColor: colors.surfaceContainerHighest,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Email analizzate: ${progress.scannedMessageCount}'
              '${usableEstimate == null ? (estimateWasExceeded ? ' (stima iniziale superata)' : '') : ' / circa $usableEstimate'}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Domini distinti rilevati (mittenti e link): ${progress.distinctDomainCount}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.tertiary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
        icon: Icons.lock_outline,
        title: 'Privacy e dati',
        description:
            'In questa sezione saranno disponibili posizione dei dati, '
            'esportazione, cancellazione e autorizzazioni concesse.',
      );
}

class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    required this.icon,
    required this.title,
    required this.description,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 44),
                  const SizedBox(height: 16),
                  Text(title,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(description, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  const Chip(label: Text('Sezione in sviluppo')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

