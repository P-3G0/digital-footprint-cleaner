import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:url_launcher/url_launcher.dart';

import 'data/account_finding_repository.dart';
import 'data/erasure_repository.dart';
import 'presentation/smart_eraser/erasure_page.dart';
import 'data/app_database.dart' hide AccountFinding;
import 'domain/account_finding.dart';
import 'domain/account_quality.dart';
import 'domain/smart_eraser/erasure_mail_monitor.dart';
import 'domain/mailbox_identity.dart';
import 'data/google_identity_runtime.dart';
import 'data/android_gmail_authorization_provider.dart';
import 'data/google_oidc_id_token_verifier.dart';
import 'domain/google_mailbox_linker.dart';
import 'domain/account_classifier.dart';
import 'domain/initial_service_catalog.dart';
import 'domain/gmail_scan_coordinator.dart';
import 'data/android_gmail_sender_metadata_scanner.dart';
import 'data/gmail_scan_position_store.dart';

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
            disabledBackgroundColor: _DfcPalette.cardBlue,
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
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _entered = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_entered) return HomeShell(repository: widget.repository);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/LUCIDEAS.png',
                    width: 320, height: 320, fit: BoxFit.contain),
                const SizedBox(height: 22),
                Text('DIGITAL FOOTPRINT CLEANER',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800, letterSpacing: 0.8)),
                const SizedBox(height: 12),
                const Text('SMART ERASER · v0.4.2', style: TextStyle(color: _DfcPalette.cyan)),
              ],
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

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  GmailScanRunControl? _activeScan;
  bool _scanReadingStarted = false;
  bool _appIsInBackground = false;

  late final List<Widget> _pages;
  final _scanPageKey = GlobalKey<_ScanPageState>();

  Future<ErasureMailReport?> _monitorMail(Map<String, DateTime> targets) async {
    final page = _scanPageKey.currentState;
    final email = page?._identity?.email;
    if (email == null || page?._gmailGrant == null || gmailAuthorization == null || _activeScan != null) {
      throw StateError('Gmail not authorized or scan busy');
    }
    return gmailAuthorization!.checkErasureMail(expectedEmail: email, targets: targets);
  }

  String? _verifiedEmail() => _scanPageKey.currentState?._identity?.email;

  ErasureMailMonitor? get _mailMonitor => gmailAuthorization == null ? null : _monitorMail;
  late final googleIdentityLinker = GoogleIdentityRuntime.createForCurrentPlatform();
  late final gmailAuthorization = GoogleIdentityRuntime.createGmailAuthorizationForCurrentPlatform();
  late final GmailScanCoordinator? gmailScanCoordinator = gmailAuthorization == null
      ? null
      : GmailScanCoordinator(
          scanner: AndroidGmailSenderMetadataScanner(gmailAuthorization!),
          classifier: const AccountClassifier(catalog: initialServiceCatalog),
          repository: widget.repository,
          positionStore: SecureGmailScanPositionStore(),
        );

  Future<void> _pauseActiveScan() async {
    final active = _activeScan;
    if (active == null || active.pauseRequested) return;
    active.requestPause();
    try {
      await gmailAuthorization?.requestScanPause();
    } catch (_) {
      // If the native pause signal is unavailable, the run still stops at the
      // current bounded lot. All completed pages remain committed.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Do not mistake Google's initial authorization UI for a background scan.
    if (state == AppLifecycleState.resumed) _appIsInBackground = false;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _appIsInBackground = true;
      if (_scanReadingStarted) unawaited(_pauseActiveScan());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_pauseActiveScan());
    super.dispose();
  }

  void _openSmartEraser({bool queue = false}) {
    final repository = widget.repository;
    if (repository is! DriftAccountFindingRepository) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ErasurePage(repository: ErasureRepository(repository.database), initialQueue: queue, monitorMail: _mailMonitor, verifiedEmail: _verifiedEmail),
    ));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pages = [
      _dashboard(),
      AccountsPage(repository: widget.repository, monitorMail: _mailMonitor, verifiedEmail: _verifiedEmail),
      ScanPage(
        key: _scanPageKey,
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
        onResetScanPosition: gmailScanCoordinator == null ? null : gmailScanCoordinator!.resetPosition,
        onPauseScan: gmailScanCoordinator == null ? null : _pauseActiveScan,
        onScanGmail: gmailScanCoordinator == null
            ? null
            : (email, onProgress) async {
                if (_activeScan != null) throw StateError('A Gmail scan is already running.');
                final control = GmailScanRunControl();
                _activeScan = control;
                _scanReadingStarted = false;
                GmailScanResult? result;
                try {
                  // Avoid reading hundreds of emails when local storage is unavailable.
                  final repository = widget.repository;
                  await repository.getAll();
                  if (repository is DriftAccountFindingRepository) {
                    await repository.saveScanFindings(const []);
                  }
                  result = await gmailScanCoordinator!.scanAll(
                    verifiedEmail: email,
                    control: control,
                    onProgress: (progress) {
                      _scanReadingStarted = true;
                      if (_appIsInBackground) unawaited(_pauseActiveScan());
                      onProgress?.call(progress);
                      if (progress.checkpointSaved && mounted) {
                        setState(_refreshFindings);
                      }
                    },
                  );
                  return result;
                } finally {
                  _activeScan = null;
                  _scanReadingStarted = false;
                  if (mounted) {
                    final completedResult = result;
                    setState(() {
                      if (completedResult != null) _lastScanResult = completedResult;
                      _refreshFindings();
                      if (completedResult != null && !completedResult.truncated &&
                          !completedResult.interrupted && _selectedIndex == 2) _selectedIndex = 1;
                    });
                  }
                }
              },
      ),
      const PrivacyPage(),
    ];
  }

  GmailScanResult? _lastScanResult;

  DashboardPage _dashboard() => DashboardPage(
        key: const ValueKey('dashboard-page'),
        repository: widget.repository,
        onOpenAccounts: () => _selectTab(1),
        onOpenScan: () => _selectTab(2),
        onOpenSmartEraser: widget.repository is DriftAccountFindingRepository
            ? () => _openSmartEraser()
            : null,
        onOpenQueue: widget.repository is DriftAccountFindingRepository
            ? () => _openSmartEraser(queue: true)
            : null,
      );

  void _refreshFindings() {
    _pages[0] = _dashboard();
    _pages[1] = AccountsPage(repository: widget.repository, scanResult: _lastScanResult, monitorMail: _mailMonitor, verifiedEmail: _verifiedEmail);
  }

  void _selectTab(int index) {
    setState(() {
      if (index == 0 || index == 1) _refreshFindings();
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
            actions: [
              if (widget.repository is DriftAccountFindingRepository)
                IconButton(
                  tooltip: 'Smart Eraser',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _openSmartEraser(),
                ),
            ],
          ),
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectTab,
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
                  onDestinationSelected: _selectTab,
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
    this.onOpenQueue,
    super.key,
  });

  final AccountFindingRepository repository;
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenScan;
  final VoidCallback? onOpenSmartEraser;
  final VoidCallback? onOpenQueue;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<List<AccountFinding>> _findingsFuture;

  @override
  void initState() {
    super.initState();
    _findingsFuture = _loadDashboard();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _findingsFuture = _loadDashboard();
  }

  Future<List<AccountFinding>> _loadDashboard() async {
    try {
      final result = await widget.repository.getAll();
      debugPrint('DFC_LOCAL_DB_READY');
      debugPrint('DFC_LOCAL_DB_STATUS_COUNTS pending=${result.where((finding) => finding.status == FindingStatus.needsReview).length} legacy=${result.where((finding) => finding.status == FindingStatus.legacyReview).length}');
      if (result.any((finding) => finding.status == FindingStatus.legacyReview)) {
        debugPrint('DFC_LOCAL_DB_LEGACY_RECOVERED');
      }
      return result;
    } catch (error) {
      final code = error is LocalDatabaseFailure ? error.code : 'db_read_unknown';
      debugPrint('DFC_LOCAL_DB_ERROR $code');
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AccountFinding>>(
      future: _findingsFuture,
      builder: (context, snapshot) {
        final findings = snapshot.data ?? const <AccountFinding>[];
        final probable = findings.where(isProbableAccount)
            .map((f) => serviceGroupKey(f.primaryDomain)).toSet();
        final review = findings.where((f) => f.status != FindingStatus.dismissed && isWeakEvidence(f))
            .map((f) => serviceGroupKey(f.primaryDomain)).toSet()
            .difference(probable).length;
        final active = probable.length;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('La tua impronta digitale', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('Trova, controlla ed elimina gli account che non usi.', style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(snapshot.hasError ? '—' : loading ? '…' : '$active', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: _DfcPalette.cyan)),
                  const Text('Account probabili'),
                ])),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(snapshot.hasError ? '—' : loading ? '…' : '$review', style: Theme.of(context).textTheme.headlineMedium),
                  const Text('Altri indizi'),
                ])),
              ]),
            )),
            if (snapshot.hasError) ...[
              const SizedBox(height: 12),
              Text('Impossibile caricare il riepilogo locale. Codice: ${snapshot.error is LocalDatabaseFailure ? (snapshot.error as LocalDatabaseFailure).code : 'db_read_unknown'}'),
              OutlinedButton(onPressed: () => setState(() => _findingsFuture = _loadDashboard()), child: const Text('Riprova')),
            ],
            const SizedBox(height: 18),
            _HomeAction(
              key: const Key('dashboard-open-scan'),
              icon: Icons.manage_search,
              title: 'Trova account',
              description: 'Scansiona Gmail per individuare servizi collegati.',
              onTap: widget.onOpenScan,
            ),
            _HomeAction(
              key: const Key('dashboard-open-accounts'),
              icon: Icons.language,
              title: 'I miei servizi',
              description: 'Controlla i risultati, conferma o escludi i servizi.',
              onTap: widget.onOpenAccounts,
            ),
            if (widget.onOpenSmartEraser != null)
              _HomeAction(
                key: const Key('dashboard-open-smart-eraser'),
                icon: Icons.delete_sweep_outlined,
                title: 'Elimina account',
                description: 'Seleziona più servizi e avvia le procedure di eliminazione.',
                onTap: widget.onOpenSmartEraser!,
                highlight: true,
              ),
            if (widget.onOpenQueue != null)
              _HomeAction(
                icon: Icons.schedule,
                title: 'Stato eliminazioni',
                description: 'Riprendi le procedure, registra conferme ed esiti.',
                onTap: widget.onOpenQueue!,
              ),
            const SizedBox(height: 12),
            const Text('Le operazioni esterne richiedono la tua autorizzazione. I risultati restano sul dispositivo.', style: TextStyle(color: _DfcPalette.paleLavender)),
            const SizedBox(height: 12),
            const Text('v0.4.2', style: TextStyle(color: _DfcPalette.cyan)),
          ],
        );
      },
    );
  }
}

class _HomeAction extends StatelessWidget {
  const _HomeAction({required this.icon, required this.title, required this.description,
    required this.onTap, this.highlight = false, super.key});
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: highlight ? _DfcPalette.cyan : _DfcPalette.cardBlue)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        leading: Icon(icon, color: _DfcPalette.cyan, size: 30),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        subtitle: Text(description),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class AccountsPage extends StatefulWidget {
  const AccountsPage({
    required this.repository,
    this.scanResult,
    this.monitorMail,
    this.verifiedEmail,
    super.key,
  });

  final AccountFindingRepository repository;
  final GmailScanResult? scanResult;
  final ErasureMailMonitor? monitorMail;
  final String? Function()? verifiedEmail;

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

  @override
  void didUpdateWidget(covariant AccountsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Impossibile caricare i dati locali. Codice: ${error is LocalDatabaseFailure ? error.code : 'db_read_unknown'}';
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

  Widget _findingCard(AccountFinding finding) => _AccountFindingCard(
        key: ValueKey(finding.id ?? finding.primaryDomain),
        finding: finding,
        onConfirm: () => _updateStatus(finding, FindingStatus.confirmed),
        onDismiss: () => _updateStatus(finding, FindingStatus.dismissed),
        onReset: () => _updateStatus(finding, FindingStatus.needsReview),
        onErase: widget.repository is DriftAccountFindingRepository && canQueueFinding(finding)
            ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ErasurePage(
                  repository: ErasureRepository(
                    (widget.repository as DriftAccountFindingRepository).database,
                  ),
                  initialDomain: finding.primaryDomain,
                  monitorMail: widget.monitorMail,
                  verifiedEmail: widget.verifiedEmail,
                ),
              ))
            : null,
      );

  List<Widget> _groupedCards(List<AccountFinding> findings) {
    final groups = <String, List<AccountFinding>>{};
    for (final finding in findings) {
      groups.putIfAbsent(serviceGroupKey(finding.primaryDomain), () => []).add(finding);
    }
    return groups.entries.map<Widget>((entry) {
      final items = entry.value;
      if (items.length == 1) return _findingCard(items.single);
      final service = catalogServiceFor(entry.key);
      final recognized = items.any((item) => item.status == FindingStatus.confirmed);
      final candidates = items.where((item) => item.status != FindingStatus.dismissed).toList();
      final canErase = items.any(canQueueFinding);
      return Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ExpansionTile(
            key: PageStorageKey('service-group-${entry.key}'),
            title: Text(service?.name ?? entry.key),
            subtitle: Text('${items.length} riscontri · un servizio${recognized ? " · riconosciuto" : ""}'),
            // Existing records and evidence remain separate inside the group.
            children: items.map(_findingCard).toList(),
          ),
          if (service != null && !recognized && candidates.isNotEmpty &&
              !isProtectedAccountDomain(entry.key))
            TextButton.icon(
              onPressed: () => _updateStatus(candidates.first, FindingStatus.confirmed),
              icon: const Icon(Icons.check),
              label: const Text('Riconosco questo servizio'),
            ),
          if (canErase && widget.repository is DriftAccountFindingRepository)
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ErasurePage(
                  repository: ErasureRepository((widget.repository as DriftAccountFindingRepository).database),
                  initialDomain: entry.key, monitorMail: widget.monitorMail,
                  verifiedEmail: widget.verifiedEmail,
                ),
              )),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Seleziona servizio per eliminare'),
            ),
        ]),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visibleFindings = _findings.asMap().entries.where((entry) {
      final finding = entry.value;
      final matchesStatus =
          _statusFilter == null || finding.status == _statusFilter ||
          (_statusFilter == FindingStatus.needsReview && finding.status == FindingStatus.legacyReview);
      final query = _searchQuery.trim().toLowerCase();
      final matchesQuery = query.isEmpty ||
          finding.serviceName.toLowerCase().contains(query) ||
          finding.primaryDomain.toLowerCase().contains(query);
      return matchesStatus && matchesQuery;
    }).toList();
    visibleFindings.sort((a, b) {
      final priority = (AccountFinding f) => isProtectedAccountDomain(f.primaryDomain)
          ? 0 : isProbableAccount(f) ? 1 : belongsInMainList(f) ? 2 : 3;
      final order = priority(a.value).compareTo(priority(b.value));
      return order != 0 ? order : b.value.confidence.compareTo(a.value.confidence);
    });

    final highlightWeak = _searchQuery.trim().isNotEmpty || _statusFilter != null;
    final primary = visibleFindings.where((entry) =>
        highlightWeak || belongsInMainList(entry.value)).map((e) => e.value).toList();
    final other = visibleFindings.where((entry) =>
        !highlightWeak && !belongsInMainList(entry.value)).map((e) => e.value).toList();

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Servizi individuati', style: Theme.of(context).textTheme.headlineSmall),
        if (widget.repository is DriftAccountFindingRepository && _findings.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ErasurePage(repository: ErasureRepository(
                  (widget.repository as DriftAccountFindingRepository).database,
                ), monitorMail: widget.monitorMail, verifiedEmail: widget.verifiedEmail),
              )),
              icon: const Icon(Icons.checklist),
              label: const Text('Seleziona account da eliminare'),
            ),
          ),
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
                          _scanResultTitle(result),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Email analizzate: ${result.scannedMessageCount}'),
                  Text('Lotti elaborati: ${result.completedLots}'),
                  Text('Account probabili nell’ultimo lotto: ${result.probableAccountCount}'),
                  Text('Altri indizi nell’ultimo lotto: ${result.weakEvidenceCount}'),
                  Text('Nuovi elementi aggiunti: ${result.newFindingsCount}'),
                  if (result.interrupted) ...[
                    const SizedBox(height: 8),
                    const Text('Connessione o risposta Gmail interrotta. I risultati già elaborati sono stati salvati; la scansione non è completa.', style: TextStyle(color: _DfcPalette.cyan)),
                  ] else if (result.truncated) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Altre email da analizzare. Torna in Scansione e premi Riprendi: ripartiremo dall’ultima pagina salvata.',
                      style: TextStyle(color: _DfcPalette.cyan),
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Gli indizi non confermano da soli l’esistenza di un account.',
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
          'Conferma solo gli account che riconosci. Tocca una scheda per vedere gli indizi.',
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
        if (_loadError != null)
          OutlinedButton(onPressed: _loadFindings, child: const Text('Riprova'))
        else if (_findings.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Nessun servizio trovato. Avvia la scansione dalla sezione Scansione.'),
          ))
        else if (visibleFindings.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Nessun servizio corrisponde ai filtri selezionati.'),
          )),
        ..._groupedCards(primary),
        if (other.isNotEmpty)
          Card(
            child: ExpansionTile(
              key: const PageStorageKey('weak-evidence-group'),
              title: Text('Altri indizi (${other.length})'),
              subtitle: const Text('Mittenti, link e newsletter: non sono account verificati.'),
              children: _groupedCards(other),
            ),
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
    super.key,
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

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (finding.status) {
      FindingStatus.needsReview => 'Da verificare',
      FindingStatus.legacyReview => 'Da riconfermare',
      FindingStatus.confirmed => 'Confermato',
      FindingStatus.dismissed => 'Escluso',
    };
    final statusColor = switch (finding.status) {
      FindingStatus.needsReview => _DfcPalette.cyan,
      FindingStatus.legacyReview => _DfcPalette.paleLavender,
      FindingStatus.confirmed => _DfcPalette.cyan,
      FindingStatus.dismissed => _DfcPalette.paleLavender,
    };

    final protected = isProtectedAccountDomain(finding.primaryDomain);
    final anomalous = hasAnomalousRepeatedHost(finding.primaryDomain);
    final quality = protected ? 'Account Google protetto' : anomalous ? 'Dominio anomalo · non selezionabile' :
        isProbableAccount(finding) ? 'Account probabile' : 'Indizio non verificato';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExpansionTile(
            key: PageStorageKey('finding-details-${finding.id ?? finding.primaryDomain}'),
            leading: Icon(protected ? Icons.lock_outline : Icons.language_outlined,
                color: _DfcPalette.cyan),
            title: Text(finding.serviceName, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(finding.primaryDomain, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(quality, style: Theme.of(context).textTheme.bodySmall),
                if (!protected) Text(statusLabel, style: TextStyle(color: statusColor)),
              ],
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              if (protected)
                const Text('Questo account è protetto da Smart Eraser perché può controllare l’accesso alla casella Gmail.'),
              if (finding.status == FindingStatus.legacyReview)
                const Text('Decisione precedente non riconosciuta. Riconosci o escludi il servizio.'),
              if (anomalous) const Text('Questo indirizzo presenta sottodomini ripetuti. Non è prova di un account e non può avviare cancellazioni.'),
              Text(finding.category),
              Text('Forza indicativa dell’indizio: ${(finding.confidence * 100).round()}%'),
              Text('Evidenze: ${finding.evidence.length}'),
              for (final evidence in finding.evidence)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(evidence.type == EvidenceType.legacyUnknown ||
                          evidence.semanticCategory == MessageSemanticCategory.legacyUnknown
                      ? '• Evidenza storica non classificata: ${evidence.description}'
                      : '• ${evidence.description}'),
                ),
              if (!anomalous) TextButton.icon(
                onPressed: () => _openPublicSearch(context),
                icon: const Icon(Icons.travel_explore),
                label: const Text('Ricerca web'),
              ),
              if (onErase != null && !protected)
                TextButton.icon(
                  onPressed: onErase,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Seleziona per eliminare'),
                ),
            ],
          ),
          if (!protected)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(spacing: 4, children: [
                if (!anomalous && finding.status != FindingStatus.confirmed)
                  TextButton.icon(onPressed: onConfirm, icon: const Icon(Icons.check),
                    label: const Text('È un mio account')),
                if (finding.status != FindingStatus.dismissed)
                  TextButton.icon(onPressed: onDismiss, icon: const Icon(Icons.close),
                    label: const Text('Non è mio / escludi')),
                if (finding.status == FindingStatus.confirmed || finding.status == FindingStatus.dismissed)
                  TextButton(onPressed: onReset, child: const Text('Annulla decisione')),
              ]),
            ),
        ],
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
    this.onResetScanPosition,
    this.onPauseScan,
    super.key,
  });

  /// Identity-only OIDC verification. This does not grant Gmail API access.
  final Future<VerifiedMailboxIdentity> Function(String email)? onVerify;
  final Future<void> Function()? onDisconnect;
  final Future<GmailAuthorizationGrant?> Function(String email)? onAuthorizeGmail;
  final Future<void> Function(String email)? onRevokeGmail;
  final Future<GmailScanResult?> Function(String email, GmailScanProgressCallback? onProgress)? onScanGmail;
  final Future<void> Function(String email)? onResetScanPosition;
  final Future<void> Function()? onPauseScan;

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
  bool _scanInProgress = false;
  bool _pauseRequested = false;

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

  Future<void> _resetScanPosition() async {
    final reset = widget.onResetScanPosition;
    final identity = _identity;
    if (reset == null || identity == null || _isBusy) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ricominciare dal più recente?'),
        content: const Text('La posizione della scansione sarà azzerata. I servizi e le decisioni già salvati restano disponibili.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ricomincia')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      await reset(identity.email);
      if (mounted) setState(() {
        _scanResult = null;
        _scanProgress = null;
        _message = 'Posizione azzerata. Avvia la scansione quando vuoi.';
        _isError = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        _message = 'Impossibile azzerare la posizione.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _requestPause() async {
    final pause = widget.onPauseScan;
    if (!_scanInProgress || _pauseRequested || pause == null) return;
    setState(() {
      _pauseRequested = true;
      _message = 'Pausa richiesta: salvataggio della pagina in corso…';
    });
    try {
      await pause();
    } catch (_) {
      if (mounted && _scanInProgress) setState(() {
        _pauseRequested = false;
        _message = 'Impossibile richiedere la pausa. Riprova.';
      });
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
          'La scansione controlla la casella Gmail in lotti automatici fino a 500 messaggi, senza limite temporale, esclusi Spam e Cestino. Si arresta a fine casella o quando metti in pausa. Puoi riprendere dal punto salvato, anche dopo aver chiuso l’app. '
          'Per ogni messaggio verranno letti mittente, data e parti testuali/HTML necessarie a estrarre i domini dei link. Questa elaborazione avviene sul dispositivo: corpi, oggetti, indirizzi completi e URL non vengono salvati né inviati al backend. '
          'Saranno salvati localmente i domini aggregati, le evidenze e il riferimento alla pagina di ripresa (non il token di accesso Gmail). '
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
      _scanInProgress = true;
      _pauseRequested = false;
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
            ? (_pauseRequested ? 'Scansione in pausa. I dati precedenti restano disponibili.' : 'Scansione annullata. I risultati precedenti restano disponibili.')
            : '${_scanResultTitle(result)}: ${result.scannedMessageCount} messaggi analizzati, ${result.newFindingsCount} nuovi elementi individuati.';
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
        'invalid_scan_response',
      };
      final code = safeCodes.contains(error.code) ||
              diagnosticCode.hasMatch(error.code)
          ? error.code
          : 'scan_error';
      setState(() {
        _message = code.startsWith('gmail_scan_list_http_400')
            ? 'La posizione di ripresa potrebbe essere scaduta. Usa Ricomincia dal più recente: i servizi già salvati non verranno cancellati.'
            : 'Scansione non completata (codice: $code). Controlla I miei servizi per eventuali risultati già salvati.';
        _isError = true;
      });
    } catch (error) {
      if (!mounted) return;
      final code = error is LocalDatabaseFailure ? error.code : error is StateError ? 'scan_validation_or_storage' : 'scan_internal_error';
      setState(() { _message = error is LocalDatabaseFailure && (_scanProgress?.scannedMessageCount ?? 0) == 0
          ? 'Scansione non avviata: archivio locale non disponibile (codice: $code).'
          : 'Scansione non completata (codice: $code). Controlla I miei servizi per eventuali risultati già salvati.'; _isError = true; });
    } finally {
      if (mounted) setState(() {
        _isBusy = false;
        _scanInProgress = false;
      });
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
                      'Il token non viene salvato. L’accesso è limitato alla lettura.',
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
                      label: Text(_isBusy ? 'Attendi…' : _scanResult?.truncated == true ? 'Riprendi scansione Gmail' : 'Avvia o riprendi scansione Gmail'),
                    ),
                    if (_scanInProgress && widget.onPauseScan != null)
                      OutlinedButton.icon(
                        key: const Key('gmail-pause-scan-button'),
                        onPressed: _pauseRequested ? null : _requestPause,
                        icon: const Icon(Icons.pause_circle_outline),
                        label: Text(_pauseRequested ? 'Pausa al prossimo salvataggio…' : 'Metti in pausa'),
                      ),
                    if (widget.onResetScanPosition != null)
                       TextButton(onPressed: _isBusy ? null : _resetScanPosition, child: const Text('Ricomincia dal più recente')),
                     if (_scanResult != null) ...[
                      const SizedBox(height: 12),
                      Text('Email analizzate: ${_scanResult!.scannedMessageCount}${_scanResult!.interrupted ? ' (risultati parziali)' : _scanResult!.truncated ? ' (puoi continuare)' : ''}'),
                      Text('Lotti elaborati: ${_scanResult!.completedLots} · Nuovi elementi: ${_scanResult!.newFindingsCount}'),
                      const Text('Consulta Account per i risultati complessivi.'),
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
                        : 'Identità Google e consenso Gmail sono stati verificati separatamente.',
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

String _scanResultTitle(GmailScanResult result) {
  if (result.paused) return 'Scansione in pausa';
  if (result.authorizationCancelled) return 'Autorizzazione interrotta';
  if (result.interrupted) return 'Scansione parziale';
  if (result.truncated) return 'Scansione da riprendere';
  return 'Scansione completata';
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
                Expanded(child: Text(failed ? 'Scansione interrotta' : switch (progress.phase) {
                  GmailScanPhase.reading => 'Lettura Gmail',
                  GmailScanPhase.classifying => 'Analisi dei servizi',
                  GmailScanPhase.saving => 'Salvataggio risultati',
                }, style: Theme.of(context).textTheme.titleMedium)),
                const SizedBox(width: 8),
                if (progress.phase == GmailScanPhase.reading && fraction != null) Text('${(fraction * 100).round()}%'),
              ],
            ),
            if (progress.lotNumber != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Lotto corrente: ${progress.lotNumber} · avanzamento complessivo non stimato'),
              ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: failed ? (fraction ?? 0.0) : progress.phase != GmailScanPhase.reading ? null : fraction,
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
              progress.lotNumber == null
                  ? 'Domini distinti rilevati (mittenti e link): ${progress.distinctDomainCount}'
                  : 'Domini rilevati nel lotto corrente: ${progress.distinctDomainCount}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.tertiary,
                  ),
            ),
            if (progress.savedFindingCount != null)
              Text('Elementi salvati: ${progress.savedFindingCount}'),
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

