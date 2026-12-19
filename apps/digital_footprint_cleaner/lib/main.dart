import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, PlatformException;
import 'package:url_launcher/url_launcher.dart';

import 'data/account_finding_repository.dart';
import 'presentation/service_presentation.dart';
import 'data/app_database.dart' hide AccountFinding;
import 'domain/account_finding.dart';
import 'domain/mailbox_identity.dart';
import 'data/google_identity_runtime.dart';
import 'data/android_gmail_authorization_provider.dart';
import 'data/google_oidc_id_token_verifier.dart';
import 'domain/google_mailbox_linker.dart';
import 'domain/account_classifier.dart';
import 'domain/initial_service_catalog.dart';
import 'domain/removal_routes.dart';
import 'domain/gmail_scan_coordinator.dart';
import 'domain/public_discovery.dart';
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
            colors: [_DfcPalette.nightBlue, _DfcPalette.cardBlue, _DfcPalette.nightBlue],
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
                    Image.asset(
                      'assets/branding/lucideas.png',
                      filterQuality: FilterQuality.high,
                      width: 360,
                      height: 220,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.shield_moon_outlined,
                        size: 120,
                        color: colors.primary,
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
                          foregroundColor: _DfcPalette.nearWhite,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Privacy first · Analisi controllata · Dati locali',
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

  @override
  void initState() {
    super.initState();
    _pages = [
      DashboardPage(
        key: UniqueKey(),
        repository: widget.repository,
        onOpenAccounts: () => _selectPage(1),
        onOpenScan: () => _selectPage(2),
      ),
      AccountsPage(repository: widget.repository),
      ScanPage(
        onSaveDiscovery: (findings) async {
          final added = await PublicDiscovery.save(widget.repository, findings);
          if (mounted) {
            setState(() {
              _pages[1] = AccountsPage(key: UniqueKey(), repository: widget.repository);
              _selectedIndex = 1;
            });
          }
          return added;
        },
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
            : (email, maxMessages, onProgress) async {
                final result = await gmailScanCoordinator!.scan(
                  verifiedEmail: email,
                  maxMessages: maxMessages,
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

  void _selectPage(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      // Preserve the ScanPage while refreshing local summaries on navigation.
      if (index == 0) {
        _pages[0] = DashboardPage(
          key: UniqueKey(),
          repository: widget.repository,
          onOpenAccounts: () => _selectPage(1),
          onOpenScan: () => _selectPage(2),
        );
      } else if (index == 1) {
        _pages[1] = AccountsPage(key: UniqueKey(), repository: widget.repository);
      }
      _selectedIndex = index;
    });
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
          ),
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectPage,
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
              Expanded(child: IndexedStack(index: _selectedIndex, children: _pages)),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectPage,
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
    super.key,
  });

  final AccountFindingRepository repository;
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenScan;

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
        final removed = findings.where((f) => f.status == FindingStatus.deletionConfirmed).length;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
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
                  title: 'Miei account',
                  value: loading ? '…' : '$confirmed',
                  icon: Icons.verified_outlined,
                  iconColor: _DfcPalette.blue,
                  note: '$excluded non pertinenti · $removed rimozioni dichiarate',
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
                      '1. Scansiona Gmail o importa la cronologia.\n'
                      '2. Riconosci i tuoi account dai risultati.\n'
                      '3. Richiedi la rimozione dei servizi che non usi più.',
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
                          label: const Text('Gestisci servizi trovati'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('dashboard-open-scan'),
                          onPressed: widget.onOpenScan,
                          icon: const Icon(Icons.manage_search),
                          label: const Text('Cerca i miei account'),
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
          ServicePresentation.of(finding).name.toLowerCase().contains(query) ||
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
                    Text(
                      'Limite raggiunto: sono stati analizzati al massimo ${result.messageLimit} messaggi. '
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
          'Scegli un servizio, controlla il motivo per cui è stato trovato e indica se ti appartiene. '
          'Le decisioni sono locali; per eliminare un account occorre una richiesta separata.',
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
              label: const Text('Miei account'),
              selected: _statusFilter == FindingStatus.confirmed,
              onSelected: (_) =>
                  setState(() => _statusFilter = FindingStatus.confirmed),
            ),
            ChoiceChip(
              label: const Text('Non pertinenti'),
              selected: _statusFilter == FindingStatus.dismissed,
              onSelected: (_) =>
                  setState(() => _statusFilter = FindingStatus.dismissed),
            ),
            ChoiceChip(
              label: const Text('Rimozioni dichiarate'),
              selected: _statusFilter == FindingStatus.deletionConfirmed,
              onSelected: (_) =>
                  setState(() => _statusFilter = FindingStatus.deletionConfirmed),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_findings.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Nessun risultato ancora. Scegli una fonte nella sezione Scansione.'),
          ))
        else if (visibleFindings.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Nessun servizio corrisponde ai filtri selezionati.'),
          )),
        Text('${visibleFindings.length} risultati su ${_findings.length}',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        for (final entry in visibleFindings)
          _AccountFindingCard(
            finding: entry.value,
            onConfirm: () => _updateStatus(entry.value, FindingStatus.confirmed),
            onDismiss: () => _updateStatus(entry.value, FindingStatus.dismissed),
            onReset: () => _updateStatus(entry.value, FindingStatus.needsReview),
            onDeletionConfirmed: () => _updateStatus(entry.value, FindingStatus.deletionConfirmed),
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
    required this.onDeletionConfirmed,
  });

  final AccountFinding finding;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;
  final VoidCallback onReset;
  final VoidCallback onDeletionConfirmed;

  Future<void> _confirmDeletion(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Account eliminato sul sito?'),
        content: const Text(
          'Conferma solo se hai completato realmente la rimozione sul servizio '
          'e, se necessario, hai ricevuto la conferma. Questa azione registra '
          'la tua dichiarazione locale: non elimina né verifica l’account esterno.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Registra eliminazione')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) onDeletionConfirmed();
  }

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


  Future<void> _openProviderRoute(BuildContext context, RemovalRoute route,
      {bool help = false}) async {
    final address = help ? route.helpUrl : route.url;
    if (address == null) return;
    if (!help && route.requiresCaution) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Controlla quale account stai per chiudere'),
          content: Text(route.note),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false),
                child: const Text('Annulla')),
            FilledButton(onPressed: () => Navigator.pop(context, true),
                child: const Text('Apri sito ufficiale')),
          ],
        ),
      );
      if (proceed != true || !context.mounted) return;
    }
    try {
      final opened = await launchUrl(Uri.parse(address),
          mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Impossibile aprire il browser. Usa la guida o la ricerca alternativa.'),
        ));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Collegamento non disponibile. Usa la guida o la ricerca alternativa.'),
        ));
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
    final service = ServicePresentation.of(finding);
    final statusLabel = switch (finding.status) {
      FindingStatus.needsReview => 'Da verificare',
      FindingStatus.confirmed => 'Mio account',
      FindingStatus.dismissed => 'Non pertinente',
      FindingStatus.deletionConfirmed => 'Rimozione dichiarata',
    };
    final statusIcon = switch (finding.status) {
      FindingStatus.needsReview => Icons.help_outline,
      FindingStatus.confirmed => Icons.check_circle_outline,
      FindingStatus.dismissed => Icons.remove_circle_outline,
      FindingStatus.deletionConfirmed => Icons.task_alt,
    };
    final removalRoute = service.isInfrastructure ? null : removalRouteForDomain(finding.primaryDomain);
    final isConfirmed = finding.status == FindingStatus.confirmed;
    final isReview = finding.status == FindingStatus.needsReview;
    final isDismissed = finding.status == FindingStatus.dismissed;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(
                backgroundColor: _DfcPalette.nightBlue,
                foregroundColor: _DfcPalette.cyan,
                child: Icon(service.isInfrastructure ? Icons.dns_outlined : Icons.language),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(service.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                Text(service.category, style: Theme.of(context).textTheme.bodyMedium),
                Text('Dominio rilevato: ${finding.primaryDomain}',
                    style: Theme.of(context).textTheme.bodySmall),
              ])),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Icon(statusIcon, color: _DfcPalette.cyan, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(statusLabel, style: const TextStyle(
                color: _DfcPalette.cyan, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 8),
            Text(service.summary),
            const SizedBox(height: 6),
            Text('${finding.evidence.length} indizi · attendibilità indicativa ${(finding.confidence * 100).round()}%',
                style: Theme.of(context).textTheme.bodySmall),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: const Text('Perché è stato trovato?'),
              subtitle: const Text('Mostra fonti, domini e date'),
              children: [
                for (final evidence in finding.evidence)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.info_outline),
                    title: Text(evidence.description),
                    subtitle: Text([
                      if (evidence.observedValue != null) evidence.observedValue!,
                      if (evidence.observedAt != null)
                        evidence.observedAt!.toLocal().toIso8601String().substring(0, 10),
                    ].join(' · ')),
                  ),
              ],
            ),
            const Divider(),
            if (isReview || isDismissed) ...[
              Text(isReview ? 'Ti appartiene questo account?' : 'Hai escluso questo indizio.',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              if (!isDismissed) ...[
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(Icons.check),
                  label: const Text('È un mio account'),
                )),
                const Text('Lo riconosco e voglio gestirlo. Non verifica l’accesso al sito.',
                    style: TextStyle(color: _DfcPalette.paleLavender)),
                const SizedBox(height: 6),
                SizedBox(width: double.infinity, child: OutlinedButton.icon(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close),
                  label: const Text('Non mi riguarda'),
                )),
                const Text('Escludi l’indizio dai miei account. Non cancella nulla.',
                    style: TextStyle(color: _DfcPalette.paleLavender)),
              ] else
                TextButton.icon(onPressed: onReset, icon: const Icon(Icons.undo),
                    label: const Text('Rimetti da verificare')),
            ],
            if (isConfirmed) ...[
              Text('Elimina account', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              const Text('Apri il sito del servizio e verifica l’account con cui sei connesso. Solo tu puoi confermare la rimozione.'),
              const SizedBox(height: 8),
              if (removalRoute != null) ...[
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  key: const Key('open-provider-removal-route'),
                  onPressed: () => _openProviderRoute(context, removalRoute),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(removalRoute.label),
                )),
                const SizedBox(height: 4),
                Text(removalRoute.note,
                    style: Theme.of(context).textTheme.bodySmall),
                if (removalRoute.helpUrl != null)
                  TextButton.icon(
                    onPressed: () => _openProviderRoute(context, removalRoute, help: true),
                    icon: const Icon(Icons.help_outline),
                    label: const Text('Guida del servizio'),
                  ),
              ] else
                const Text('Non abbiamo ancora un collegamento verificato per questo dominio.'),
              const SizedBox(height: 6),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                key: const Key('request-account-deletion'),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _DeletionRequestDialog(serviceName: service.name),
                ),
                icon: const Icon(Icons.mail_outline),
                label: const Text('Richiedi cancellazione via email'),
              )),
              TextButton.icon(
                onPressed: () => _openDeletionSearch(context),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Cerca procedura alternativa sul web'),
              ),
              OutlinedButton.icon(
                onPressed: () => _confirmDeletion(context),
                icon: const Icon(Icons.task_alt),
                label: const Text('Ho ricevuto conferma di rimozione'),
              ),
              TextButton.icon(onPressed: onReset, icon: const Icon(Icons.undo),
                  label: const Text('Rimetti da verificare')),
            ],
            if (finding.status == FindingStatus.deletionConfirmed) ...[
              const Text('Hai dichiarato di aver completato la rimozione. L’app non l’ha verificata presso il servizio.'),
              TextButton.icon(onPressed: onReset, icon: const Icon(Icons.undo),
                  label: const Text('Rimetti da verificare')),
            ],
            if (isReview || isConfirmed)
              TextButton.icon(
                onPressed: () => _openPublicSearch(context),
                icon: const Icon(Icons.travel_explore),
                label: const Text('Identifica il servizio sul web'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Opens an editable message in the user's mail application, never sends it.
/// The receiving address must be supplied by the user from an official source.
class _DeletionRequestDialog extends StatefulWidget {
  const _DeletionRequestDialog({required this.serviceName});
  final String serviceName;

  @override
  State<_DeletionRequestDialog> createState() => _DeletionRequestDialogState();
}

class _DeletionRequestDialogState extends State<_DeletionRequestDialog> {
  final _recipient = TextEditingController();
  String? _feedback;
  bool _busy = false;

  String get _subject => 'Richiesta chiusura account - ${widget.serviceName}';
  String get _body => 'Buongiorno,\n\n'
      'chiedo la chiusura del mio account presso ${widget.serviceName} '
      'associato all’indirizzo da cui invio questa email e la cancellazione '
      'dei dati personali che non devono essere conservati. '
      'Vi chiedo di indicarmi eventuali passaggi di verifica e di confermare '
      'quando la richiesta sarà stata completata.\n\nGrazie.';

  @override
  void dispose() {
    _recipient.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: '$_subject\n\n$_body'));
      if (mounted) setState(() => _feedback = 'Testo copiato. Nessuna richiesta inviata.');
    } catch (_) {
      if (mounted) setState(() => _feedback = 'Copia non disponibile su questo dispositivo.');
    }
  }

  Future<void> _compose() async {
    final address = _recipient.text.trim();
    if (!isSingleDeletionContact(address)) {
      setState(() => _feedback = 'Inserisci un solo indirizzo email valido del servizio.');
      return;
    }
    setState(() { _busy = true; _feedback = null; });
    try {
      final uri = Uri(scheme: 'mailto', path: address,
          query: 'subject=${Uri.encodeComponent(_subject)}&body=${Uri.encodeComponent(_body)}');
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) setState(() => _feedback = opened
          ? 'Bozza aperta. Controlla il destinatario, usa la casella associata al servizio e invia manualmente.'
          : 'Nessuna app email disponibile. Puoi copiare il testo.');
    } catch (_) {
      if (mounted) setState(() => _feedback = 'Impossibile aprire l’app email. Puoi copiare il testo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Richiesta a ${widget.serviceName}'),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Inserisci l’indirizzo privacy o assistenza pubblicato dal servizio. '
              'L’app non inventa il destinatario e non invia automaticamente.'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('deletion-request-recipient'),
            controller: _recipient,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email ufficiale del servizio'),
          ),
          const SizedBox(height: 12),
          Text(_subject, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SelectableText(_body),
          if (_feedback != null) ...[
            const SizedBox(height: 8),
            Text(_feedback!, style: const TextStyle(color: _DfcPalette.cyan)),
          ],
        ],
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Chiudi')),
        TextButton(onPressed: _busy ? null : _copy, child: const Text('Copia testo')),
        FilledButton(onPressed: _busy ? null : _compose, child: const Text('Apri bozza email')),
      ],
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
    this.onSaveDiscovery,
    super.key,
  });

  /// Identity-only OIDC verification. This does not grant Gmail API access.
  final Future<VerifiedMailboxIdentity> Function(String email)? onVerify;
  final Future<void> Function()? onDisconnect;
  final Future<GmailAuthorizationGrant?> Function(String email)? onAuthorizeGmail;
  final Future<void> Function(String email)? onRevokeGmail;
  final Future<GmailScanResult?> Function(String email, int maxMessages, GmailScanProgressCallback? onProgress)? onScanGmail;
  final Future<int> Function(List<AccountFinding> findings)? onSaveDiscovery;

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
  int _requestedMessageLimit = GmailScanCoordinator.maxMessagesPerScan;
  static const _discovery = PublicDiscovery(catalog: initialServiceCatalog);

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _importHistory() async {
    final save = widget.onSaveDiscovery;
    if (save == null || _isBusy) return;
    setState(() {
      _isBusy = true;
      _isError = false;
      _message = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Cronologia',
            extensions: ['json', 'txt'],
            mimeTypes: ['application/json', 'text/plain'],
          ),
        ],
      );
      if (file == null || !mounted) return;
      if (await file.length() > PublicDiscovery.maxImportBytes) {
        throw const FormatException('File troppo grande.');
      }
      final findings = _discovery.history(await file.readAsString());
      if (findings.isEmpty) {
        if (mounted) setState(() => _message = 'Nessun URL web valido nel file selezionato.');
        return;
      }
      final added = await save(findings);
      if (mounted) setState(() => _message = 'Cronologia importata: ${findings.length} domini/servizi, $added nuovi.');
    } on FormatException catch (_) {
      if (mounted) setState(() {
        _message = 'Importazione non riuscita: usa un file BrowserHistory.json di Google Takeout o un TXT con un URL per riga (max 5 MB, 10.000 record e 1.000 domini).';
        _isError = true;
      });
    } catch (_) {
      if (mounted) setState(() {
        _message = 'Importazione interrotta. Verifica gli elementi eventualmente già salvati e riprova.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _searchVerifiedEmail() async {
    final identity = _identity;
    if (identity == null || _isBusy) return;
    final consent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cercare la tua email sul web?'),
        content: const Text(
          'Se continui, il browser comunicherà a Google il tuo indirizzo email '
          'verificato, tra virgolette, come query di ricerca pubblica. Il motore '
          'può registrarla secondo le proprie impostazioni. Non saranno '
          'trasmessi messaggi, token o cronologia. I risultati non provano '
          'necessariamente una registrazione.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Apri ricerca Google')),
        ],
      ),
    );
    if (consent != true || !mounted) return;
    try {
      final opened = await launchUrl(
        PublicDiscovery.exactEmailSearch(identity),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        setState(() { _message = 'Impossibile aprire il browser.'; _isError = true; });
      }
    } catch (_) {
      if (mounted) setState(() { _message = 'Ricerca web non disponibile.'; _isError = true; });
    }
  }

  Future<void> _importWebResults() async {
    final save = widget.onSaveDiscovery;
    if (save == null || _identity == null || _isBusy) return;
    var urls = '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Aggiungi risultati web verificati da te'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Incolla solo gli URL delle pagine pubbliche che hai controllato e sulle quali compare la tua email. Un URL per riga. L’app conserva soltanto i domini, senza visitare le pagine.'),
              const SizedBox(height: 12),
              TextField(
                key: const Key('public-web-results-input'),
                maxLines: 5,
                maxLength: 25000,
                decoration: const InputDecoration(hintText: 'https://esempio.it/pagina'),
                onChanged: (value) => urls = value,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salva indizi')),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() { _isBusy = true; _isError = false; _message = null; });
    try {
      final findings = _discovery.webResults(urls);
      if (findings.isEmpty) {
        if (mounted) setState(() => _message = 'Nessun URL web valido.');
        return;
      }
      final added = await save(findings);
      if (mounted) setState(() => _message = 'Risultati web importati: ${findings.length} domini/servizi, $added nuovi.');
    } catch (_) {
      if (mounted) setState(() {
        _message = 'Importazione web interrotta. Verifica gli elementi eventualmente già salvati.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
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
      _scanResult = null;
      _scanProgress = null;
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
        content: Text(
          'La scansione esaminerà al massimo $_requestedMessageLimit messaggi degli ultimi 365 giorni, in tutta la casella Gmail: posta in arrivo, archivio ed etichette, inclusi Spam e Cestino. '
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
      final result = await scan(identity.email, _requestedMessageLimit, (progress) {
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
        final quota = code.contains('rateLimitExceeded') ||
            code.contains('userRateLimitExceeded') || code.contains('http_429') ||
            code.contains('quotaExceeded') || code.contains('dailyLimitExceeded');
        _message = quota
            ? 'Google ha ancora limitato le richieste dopo i tentativi automatici (codice: $code). Attendi prima di riprovare. Nessun risultato di questa risposta incompleta è stato salvato.'
            : 'Scansione non completata (codice: $code). Verifica i risultati già presenti prima di riprovare.';
        _isError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() { _message = 'Scansione non completata. Verifica gli elementi eventualmente già salvati.'; _isError = true; });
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
        _scanResult = null;
        _scanProgress = null;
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
        _scanResult = null;
        _scanProgress = null;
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
          label: Text(_isBusy ? 'Verifica in corso…' : 'Verifica proprietà email'),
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
                      label: const Text('Consenti analisi Gmail (sola lettura)'),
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
                    Text(
                      _scanProgress == null && _scanResult == null
                          ? 'Google ha confermato il consenso gmail.readonly e la corrispondenza della casella. '
                              'Il token non viene salvato: nessuna email è stata letta e la scansione non è stata avviata.'
                          : 'Google ha confermato il consenso gmail.readonly. Il token non viene salvato; la scansione è stata avviata.',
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
                    const Text('Dimensione campione Gmail'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final limit in [25, 100, GmailScanCoordinator.maxMessagesPerScan])
                          ChoiceChip(
                            label: Text('$limit email'),
                            selected: _requestedMessageLimit == limit,
                            onSelected: _isBusy ? null : (_) => setState(() => _requestedMessageLimit = limit),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text('In caso di errore di quota prova prima con 25 email. Ogni scansione riparte dai messaggi più recenti.'),
                    const SizedBox(height: 12),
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
                      label: const Text('Revoca accesso dell’app a Gmail'),
                    ),
                    const Text('Interrompe l’accesso di questa app alla casella. Non revoca gli accessi agli altri siti.'),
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
                        : 'Identità Google e consenso Gmail sono stati verificati separatamente.',
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('google-identity-disconnect-button'),
                    onPressed: _isBusy ? null : _disconnect,
                    icon: const Icon(Icons.logout),
                    label: const Text('Disconnetti identità Google'),
                  ),
                  const Text('Chiude la sessione nell’app. Per revocare il consenso Gmail usa il pulsante separato.'),
                ],
              ),
            ),
          ),
        ],
        if (widget.onSaveDiscovery != null) ...[
          const SizedBox(height: 24),
          Text('Altre fonti', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('Usa soltanto dati del tuo profilo. Le fonti sono indipendenti; nessuna viene interrogata automaticamente.'),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Cronologia browser', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text('Seleziona BrowserHistory.json da Google Takeout oppure un file TXT con un URL per riga. Elaborazione locale: vengono conservati soltanto domini e provenienza. Una visita non prova un accesso.'),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('history-import-button'),
                    onPressed: _isBusy ? null : _importHistory,
                    icon: const Icon(Icons.history),
                    label: const Text('Importa cronologia'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ricerca pubblica della tua email', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text('Cerca l’indirizzo esatto su Google. Controlla le pagine trovate e aggiungi gli URL pertinenti all’inventario. Nessuna ricerca automatica o tentativo di accesso.'),
                  if (_identity == null) const Text('Verifica prima la tua identità Google. La verifica nella versione attuale è disponibile su Android.'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('verified-email-search-button'),
                        onPressed: _identity == null || _isBusy ? null : _searchVerifiedEmail,
                        icon: const Icon(Icons.travel_explore),
                        label: const Text('Cerca la mia email'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('public-web-results-button'),
                        onPressed: _identity == null || _isBusy ? null : _importWebResults,
                        icon: const Icon(Icons.add_link),
                        label: const Text('Aggiungi risultati web'),
                      ),
                    ],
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
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text('Privacy e controllo', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      const Card(child: Padding(padding: EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.verified_user_outlined),
            title: Text('Proprietà della casella'), subtitle: Text('Verifica che l’indirizzo Google sia tuo, senza leggere i messaggi.')),
          Divider(),
          ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.lock_outline),
            title: Text('Gmail in sola lettura'), subtitle: Text('L’autorizzazione separata permette la scansione, non l’invio o la cancellazione delle email.')),
          Divider(),
          ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.storage_outlined),
            title: Text('Risultati locali'), subtitle: Text('Gli indizi e le tue decisioni sono salvati sul dispositivo.')),
          Divider(),
          ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.mail_outline),
            title: Text('Richieste di cancellazione'), subtitle: Text('L’app prepara un testo. Controlla il contatto ufficiale e invia la richiesta dalla tua app email. Nessuna cancellazione automatica.')),
          Divider(),
          ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.block_outlined),
            title: Text('Revocare Gmail'), subtitle: Text('Nella sezione Scansione puoi revocare l’autorizzazione di Digital Footprint Cleaner.')),
        ],
      ))),
    ],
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
