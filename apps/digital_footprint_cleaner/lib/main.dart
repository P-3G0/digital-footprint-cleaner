import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, PlatformException;
import 'package:url_launcher/url_launcher.dart';

import 'data/account_finding_repository.dart';
import 'data/gmail_scan_checkpoint_store.dart';
import 'data/secure_credential_store.dart';
import 'presentation/service_presentation.dart';
import 'data/app_database.dart' hide AccountFinding;
import 'domain/account_finding.dart';
import 'domain/finding_insights.dart';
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
  late final gmailCheckpoint = GmailScanCheckpointStore(FlutterSecureKeyValueStorage());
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
        onOpenAccounts: (filter) => _selectPage(1, filter: filter),
        onOpenScan: () => _selectPage(2),
      ),
      AccountsPage(repository: widget.repository),
      ScanPage(
        checkpointStore: gmailAuthorization == null ? null : gmailCheckpoint,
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
            : (email, maxMessages, periodDays, onProgress) async {
                final result = await gmailScanCoordinator!.scan(
                  verifiedEmail: email,
                  maxMessages: maxMessages,
                  periodDays: periodDays,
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
      PrivacyPage(onOpenScan: () => _selectPage(2)),
    ];
  }

  void _selectPage(int index, {FindingStatus? filter = FindingStatus.needsReview}) {
    if (index == _selectedIndex) return;
    setState(() {
      // Preserve the ScanPage while refreshing local summaries on navigation.
      if (index == 0) {
        _pages[0] = DashboardPage(
          key: UniqueKey(),
          repository: widget.repository,
          onOpenAccounts: (filter) => _selectPage(1, filter: filter),
          onOpenScan: () => _selectPage(2),
        );
      } else if (index == 1) {
        _pages[1] = AccountsPage(key: UniqueKey(), repository: widget.repository, initialFilter: filter);
      }
      _selectedIndex = index;
    });
  }

  static const _titles = <String>[
    'Panoramica',
    'Account trovati',
    'Scansione',
    'Strumenti',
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
                Expanded(child: Text(_titles[_selectedIndex], overflow: TextOverflow.ellipsis)),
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
                      icon: Icon(Icons.tune),
                      label: Text('Strumenti'),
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
                      icon: Icon(Icons.tune),
                      label: 'Strumenti',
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
  final ValueChanged<FindingStatus?> onOpenAccounts;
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
        final review = findings.where((f) => f.status.requiresDecision).length;
        final kept = findings.where((f) => f.status == FindingStatus.kept).length;
        final pending = findings.where((f) => f.status == FindingStatus.removalPending).length;
        final excluded = findings.where((f) => f.status == FindingStatus.dismissed).length;
        final removed = findings.where((f) => f.status == FindingStatus.deletionConfirmed).length;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        String count(int value) => loading ? '…' : '$value';
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('La tua pulizia digitale', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('${findings.length} servizi individuati · tocca un riepilogo per gestirli.'),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              key: const Key('dashboard-open-accounts'),
              onPressed: () => widget.onOpenAccounts(FindingStatus.needsReview),
              icon: const Icon(Icons.fact_check_outlined),
              label: Text('Rivedi ${count(review)} account'),
            )),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              key: const Key('dashboard-open-scan'),
              onPressed: widget.onOpenScan,
              icon: const Icon(Icons.manage_search),
              label: const Text('Nuova scansione'),
            )),
            const SizedBox(height: 18),
            LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth >= 660 ? 3 : 2;
              final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(spacing: 10, runSpacing: 10, children: [
                MetricCard(width: width, title: 'Da decidere', value: count(review),
                    icon: Icons.fact_check_outlined, iconColor: _DfcPalette.magenta,
                    onTap: () => widget.onOpenAccounts(FindingStatus.needsReview)),
                MetricCard(width: width, title: 'Mantenuti', value: count(kept),
                    icon: Icons.bookmark_added_outlined, iconColor: _DfcPalette.cyan,
                    onTap: () => widget.onOpenAccounts(FindingStatus.kept)),
                MetricCard(width: width, title: 'Da eliminare', value: count(pending),
                    icon: Icons.delete_outline, iconColor: _DfcPalette.magenta,
                    onTap: () => widget.onOpenAccounts(FindingStatus.removalPending)),
                MetricCard(width: width, title: 'Rimossi (dich.)', value: count(removed),
                    icon: Icons.task_alt, iconColor: _DfcPalette.cyan,
                    onTap: () => widget.onOpenAccounts(FindingStatus.deletionConfirmed)),
                MetricCard(width: width, title: 'Non pertinenti', value: count(excluded),
                    icon: Icons.remove_circle_outline, iconColor: _DfcPalette.paleLavender,
                    onTap: () => widget.onOpenAccounts(FindingStatus.dismissed)),
                MetricCard(width: width, title: 'Tutti i servizi', value: count(findings.length),
                    icon: Icons.language, iconColor: _DfcPalette.blue,
                    onTap: () => widget.onOpenAccounts(null)),
              ]);
            }),
            const SizedBox(height: 16),
            const Card(child: Padding(padding: EdgeInsets.all(14), child: Text(
              'MANTIENI: non ti verrà riproposto nelle nuove verifiche. '
              'ELIMINA: apre il percorso di chiusura del servizio. '
              'La rimozione non viene dichiarata completata finché non la confermi.',
            ))),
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
    required this.width, required this.title, required this.value,
    required this.icon, required this.iconColor, required this.onTap, super.key,
  });
  final double width;
  final String title;
  final String value;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 22, color: iconColor),
              const Spacer(),
              const Icon(Icons.chevron_right, size: 18),
            ]),
            const SizedBox(height: 6),
            Text(value, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
            Text(title, style: Theme.of(context).textTheme.bodyMedium),
          ]),
        ),
      ),
    ),
  );
}

typedef ExternalLinkLauncher = Future<bool> Function(Uri uri, LaunchMode mode);

Future<bool> _defaultExternalLinkLauncher(Uri uri, LaunchMode mode) =>
    launchUrl(uri, mode: mode);


class AccountsPage extends StatefulWidget {
  const AccountsPage({
    required this.repository,
    this.scanResult,
    this.initialFilter = FindingStatus.needsReview,
    this.linkLauncher = _defaultExternalLinkLauncher,
    super.key,
  });
  final AccountFindingRepository repository;
  final GmailScanResult? scanResult;
  final FindingStatus? initialFilter;
  final ExternalLinkLauncher linkLauncher;

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  String _searchQuery = '';
  late FindingStatus? _statusFilter;
  FindingSignal? _signalFilter;
  List<AccountFinding> _findings = [];
  bool _isLoading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialFilter;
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

  Future<bool> _updateStatus(AccountFinding finding, FindingStatus status) async {
    if (_saving) return false;
    setState(() { _saving = true; _loadError = null; });
    try {
      await widget.repository.updateStatus(finding, status);
      await _loadFindings();
      return true;
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Impossibile salvare la decisione. Riprova.');
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Decisione non salvata. Riprova.')));
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _keep(AccountFinding finding) async {
    if (await _updateStatus(finding, FindingStatus.kept) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Account mantenuto. Non verrà riproposto nelle nuove verifiche.')));
    }
  }

  Future<void> _startRemoval(AccountFinding finding) async {
    if (_saving) return;
    if (finding.status != FindingStatus.removalPending) {
      if (!await _updateStatus(finding, FindingStatus.removalPending) || !mounted) return;
      setState(() => _statusFilter = FindingStatus.removalPending);
    }
    if (!mounted) return;
    final removed = await showDialog<bool>(
      context: context,
      builder: (_) => _AccountRemovalDialog(
        finding: finding, launcher: widget.linkLauncher,
      ),
    );
    if (removed == true && mounted) {
      await _updateStatus(finding, FindingStatus.deletionConfirmed);
    }
  }

  Future<void> _openGmail() async {
    final opened = await _openExternalLink(widget.linkLauncher, Uri.parse('https://mail.google.com/'));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(opened
        ? 'In Gmail cerca Gestisci abbonamenti. Verifica prima la casella.'
        : 'Impossibile aprire Gmail. Puoi usare la tua app Gmail.')));
  }

  bool _matchesFilter(AccountFinding finding) {
    if (_statusFilter == null) return true;
    if (_statusFilter == FindingStatus.needsReview) return finding.status.requiresDecision;
    return finding.status == _statusFilter;
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchQuery.trim().toLowerCase();
    final visibleFindings = _findings.where((finding) =>
        _matchesFilter(finding) && (_signalFilter == null || FindingInsights(finding).signal == _signalFilter) && (query.isEmpty ||
          ServicePresentation.of(finding).name.toLowerCase().contains(query) ||
          finding.serviceName.toLowerCase().contains(query) ||
          finding.primaryDomain.toLowerCase().contains(query))).toList();
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    final reviewCount = _findings.where((f) => f.status.requiresDecision).length;
    final pendingCount = _findings.where((f) => f.status == FindingStatus.removalPending).length;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text('Servizi individuati', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('$reviewCount da decidere · $pendingCount da eliminare'),
        if (widget.scanResult case final result?)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 8),
            child: Padding(padding: const EdgeInsets.all(12), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ultima scansione', style: Theme.of(context).textTheme.titleMedium),
                Text('Email analizzate: ${result.scannedMessageCount} · nuovi elementi: ${result.newFindingsCount}'),
                Text('Periodo: ultimi ${result.periodDays} giorni'),
                Text('Da decidere nel campione: ${result.decisionFindings.length}'),
                if (result.truncated)
                  Text('Campione limitato a ${result.messageLimit} messaggi, non tutta la casella.'),
                const Text('Le decisioni già salvate sono conservate.'),
              ],
            )),
          ),
        if (_loadError != null)
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(_loadError!))),
        const SizedBox(height: 10),
        TextField(
          key: const Key('account-search-field'),
          decoration: const InputDecoration(labelText: 'Cerca servizio o dominio',
              prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
          onChanged: (value) => setState(() => _searchQuery = value),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final option in <(FindingStatus?, String)>[
            (FindingStatus.needsReview, 'Da decidere'),
            (FindingStatus.removalPending, 'Da eliminare'),
            (FindingStatus.kept, 'Mantenuti'),
            (FindingStatus.deletionConfirmed, 'Rimossi (dich.)'),
            (FindingStatus.dismissed, 'Non pertinenti'),
            (null, 'Tutti'),
          ])
            ChoiceChip(label: Text(option.$2), selected: _statusFilter == option.$1,
                onSelected: _saving ? null : (_) => setState(() => _statusFilter = option.$1)),
        ]),
        const SizedBox(height: 8),
        DropdownButton<FindingSignal?>(
          key: const Key('signal-filter'),
          isExpanded: true,
          value: _signalFilter,
          hint: const Text('Tutti i tipi di indizio'),
          items: [
            const DropdownMenuItem<FindingSignal?>(value: null, child: Text('Tutti i tipi di indizio')),
            for (final signal in FindingSignal.values)
              DropdownMenuItem<FindingSignal?>(value: signal, child: Text(signal.label)),
          ],
          onChanged: _saving ? null : (value) => setState(() => _signalFilter = value),
        ),
        if (_saving) const LinearProgressIndicator(),
        Text('${visibleFindings.length} su ${_findings.length} servizi',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        if (visibleFindings.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(
            _findings.isEmpty
              ? 'Nessun servizio ancora. Avvia la scansione.'
              : _signalFilter != null
                ? 'Nessun servizio con questo tipo di indizio.'
                : query.isNotEmpty
                ? 'Nessun servizio corrisponde alla ricerca.'
                : _statusFilter == FindingStatus.needsReview
                  ? 'Nessuna nuova decisione da prendere. I servizi mantenuti sono nella scheda Mantenuti.'
                  : 'Nessun servizio in questa categoria.',
          ))),
        for (final finding in visibleFindings)
          _AccountFindingCard(
            key: ValueKey(finding.id ?? finding.primaryDomain),
            finding: finding,
            enabled: !_saving,
            onKeep: () => _keep(finding),
            onRemove: () => _startRemoval(finding),
            onDismiss: () => _updateStatus(finding, FindingStatus.dismissed),
            onReset: () => _updateStatus(finding, FindingStatus.needsReview),
            onNewsletters: () => _openGmail(),
          ),
      ],
    );
  }
}

class _AccountFindingCard extends StatelessWidget {
  const _AccountFindingCard({
    required this.finding, required this.enabled,
    required this.onKeep, required this.onRemove,
    required this.onDismiss, required this.onReset, required this.onNewsletters, super.key,
  });
  final AccountFinding finding;
  final bool enabled;
  final VoidCallback onKeep;
  final VoidCallback onRemove;
  final VoidCallback onDismiss;
  final VoidCallback onReset;
  final VoidCallback onNewsletters;

  @override
  Widget build(BuildContext context) {
    final service = ServicePresentation.of(finding);
    final statusLabel = switch (finding.status) {
      FindingStatus.needsReview => 'Da decidere',
      FindingStatus.confirmed => 'Riconosciuto · da decidere',
      FindingStatus.dismissed => 'Non pertinente',
      FindingStatus.deletionConfirmed => 'Rimozione dichiarata',
      FindingStatus.kept => 'Mantenuto',
      FindingStatus.removalPending => 'Da eliminare',
    };
    final isReview = finding.status.requiresDecision;
    final isPending = finding.status == FindingStatus.removalPending;
    final isKept = finding.status == FindingStatus.kept;
    final insights = FindingInsights(finding);
    final latest = insights.latestObservedAt;
    String date(DateTime value) => value.toLocal().toIso8601String().substring(0, 10);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(backgroundColor: _DfcPalette.nightBlue,
                foregroundColor: _DfcPalette.cyan,
                child: Icon(service.isInfrastructure ? Icons.dns_outlined : Icons.language)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(service.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text(service.category),
              Text(finding.primaryDomain, style: Theme.of(context).textTheme.bodySmall),
            ])),
          ]),
          const SizedBox(height: 8),
          Text(statusLabel, style: const TextStyle(color: _DfcPalette.cyan, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(insights.signal.label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(insights.explanation, style: Theme.of(context).textTheme.bodyMedium),
          if (service.category == 'Servizio non identificato')
            const Text('Nome del servizio non verificato.'),
          const SizedBox(height: 4),
          Text('${finding.evidence.length} indizi${latest == null ? '' : ' · ultimo indizio: ${date(latest)}'}',
              style: Theme.of(context).textTheme.bodySmall),
          if (insights.latestAccountSignalAt case final accountDate?)
            Text('Ultimo segnale account: ${date(accountDate)}', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          if (insights.signal == FindingSignal.newsletter && isReview)
            TextButton(onPressed: enabled ? onNewsletters : null, child: const Text('Apri Gmail per disiscriverti')),
          if (isReview) ...[
            Row(children: [
              Expanded(child: FilledButton(
                key: Key('keep-${finding.id ?? finding.primaryDomain}'),
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: enabled ? onKeep : null, child: const Text('MANTIENI'),
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(
                key: Key('remove-${finding.id ?? finding.primaryDomain}'),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: enabled ? onRemove : null, child: const Text('ELIMINA'),
              )),
            ]),
            const SizedBox(height: 4),
            const Text('Mantieni = non riproporre · Elimina = apri la procedura di chiusura.',
                style: TextStyle(color: _DfcPalette.paleLavender)),
            TextButton(onPressed: enabled ? onDismiss : null, child: const Text('Non è un mio account')),
          ],
          if (isPending) ...[
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: enabled ? onRemove : null, icon: const Icon(Icons.open_in_new),
              label: const Text('Completa eliminazione'),
            )),
            TextButton(onPressed: enabled ? onKeep : null, child: const Text('MANTIENI invece')),
            TextButton(onPressed: enabled ? onReset : null, child: const Text('Rimetti da decidere')),
          ],
          if (isKept) ...[
            const Text('Non sarà mostrato nelle nuove verifiche.'),
            TextButton(onPressed: enabled ? onRemove : null, child: const Text('ELIMINA')),
            TextButton(onPressed: enabled ? onReset : null, child: const Text('Rimetti da decidere')),
          ],
          if (!isReview && !isPending && !isKept) ...[
            if (finding.status == FindingStatus.deletionConfirmed)
              const Text('Rimozione dichiarata da te, non verificata dal sito.'),
            TextButton(onPressed: enabled ? onReset : null, child: const Text('Rimetti da decidere')),
          ],
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: const Text('Perché è stato trovato?'),
            children: [
              for (final evidence in finding.evidence)
                ListTile(dense: true, contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.info_outline),
                    title: Text(evidence.description),
                    subtitle: Text([
                      if (evidence.observedValue != null) evidence.observedValue!,
                      if (evidence.observedAt != null)
                        evidence.observedAt!.toLocal().toIso8601String().substring(0, 10),
                    ].join(' · '))),
            ],
          ),
        ]),
      ),
    );
  }
}

/// One removal panel. It only opens provider-owned pages or a search. It does
/// not send email, post forms, use credentials or mark removal on link launch.
class _AccountRemovalDialog extends StatefulWidget {
  const _AccountRemovalDialog({required this.finding, required this.launcher});
  final AccountFinding finding;
  final ExternalLinkLauncher launcher;

  @override
  State<_AccountRemovalDialog> createState() => _AccountRemovalDialogState();
}

class _AccountRemovalDialogState extends State<_AccountRemovalDialog> {
  bool _opening = false;
  String? _feedback;

  Future<void> _open(Uri uri) async {
    if (_opening) return;
    setState(() { _opening = true; _feedback = null; });
    bool opened = false;
    // A platform-default handler is an alternative if the forced external
    // browser is unavailable. Neither path submits a removal.
    for (final mode in [LaunchMode.externalApplication, LaunchMode.platformDefault]) {
      try {
        opened = await widget.launcher(uri, mode);
      } catch (_) {
        opened = false;
      }
      if (opened) break;
    }
    if (!mounted) return;
    setState(() {
      _opening = false;
      _feedback = opened
          ? 'Pagina aperta. Completa la procedura sul sito, poi torna qui.'
          : 'Nessun browser disponibile. Copia il collegamento e aprilo manualmente.';
    });
  }

  Future<void> _copy(Uri uri) async {
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (mounted) setState(() => _feedback = 'Collegamento copiato. Nessun account eliminato.');
    } catch (_) {
      if (mounted) setState(() => _feedback = 'Copia non disponibile. Seleziona il collegamento visualizzato.');
    }
  }

  Future<void> _confirmRemoved() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hai completato la rimozione?'),
        content: const Text('Conferma solo dopo che il servizio ha effettivamente chiuso l’account. L’app non può verificarlo automaticamente.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Non ancora')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confermo la rimozione')),
        ],
      ),
    );
    if (confirmed == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final service = ServicePresentation.of(widget.finding);
    final route = service.isInfrastructure ? null : removalRouteForDomain(widget.finding.primaryDomain);
    final search = Uri.https('www.google.com', '/search', {
      'q': '${service.name} ${widget.finding.primaryDomain} elimina account sito ufficiale',
    });
    final target = route == null ? search : Uri.parse(route.url);
    return AlertDialog(
      title: Text('Elimina ${service.name}'),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Salvato in Da eliminare. Nessuna cancellazione è ancora avvenuta.'),
          const SizedBox(height: 12),
          Text(route?.note ?? 'Non abbiamo un collegamento verificato. Cerca la procedura sul sito ufficiale e controlla il dominio prima di accedere.'),
          if (route?.requiresCaution == true) const SizedBox(height: 6),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('open-provider-removal-route'),
            onPressed: _opening ? null : () => _open(target),
            icon: const Icon(Icons.open_in_new),
            label: Text(route?.label ?? 'Cerca procedura ufficiale'),
          ),
          SelectableText(target.toString(), style: Theme.of(context).textTheme.bodySmall),
          TextButton.icon(
            onPressed: _opening ? null : () => _copy(target),
            icon: const Icon(Icons.copy),
            label: const Text('Copia collegamento'),
          ),
          if (route?.helpUrl != null)
            TextButton(onPressed: _opening ? null : () => _open(Uri.parse(route!.helpUrl!)),
                child: const Text('Guida ufficiale del servizio')),
          if (route != null)
            TextButton(onPressed: _opening ? null : () => _open(search),
                child: const Text('Cerca percorso alternativo')),
          if (_feedback != null) Text(_feedback!, style: const TextStyle(color: _DfcPalette.cyan)),
        ],
      )),
      actions: [
        TextButton(onPressed: _opening ? null : () => Navigator.pop(context, false),
            child: const Text('Completerò dopo')),
        OutlinedButton(onPressed: _opening ? null : _confirmRemoved,
            child: const Text('Ho eliminato l’account')),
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
    this.checkpointStore,
    super.key,
  });

  /// Identity-only OIDC verification. This does not grant Gmail API access.
  final Future<VerifiedMailboxIdentity> Function(String email)? onVerify;
  final Future<void> Function()? onDisconnect;
  final Future<GmailAuthorizationGrant?> Function(String email)? onAuthorizeGmail;
  final Future<void> Function(String email)? onRevokeGmail;
  final Future<GmailScanResult?> Function(String email, int maxMessages, int periodDays, GmailScanProgressCallback? onProgress)? onScanGmail;
  final Future<int> Function(List<AccountFinding> findings)? onSaveDiscovery;
  final GmailScanCheckpointStore? checkpointStore;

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
  int _periodDays = GmailScanCoordinator.lookbackDays;
  DateTime? _lastCompleteScan;
  bool _useCheckpoint = false;
  bool _checkpointUnavailable = false;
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
      _lastCompleteScan = null;
      _useCheckpoint = false;
      _checkpointUnavailable = false;
    });

    try {
      final identity = await verify(email);
      DateTime? checkpoint;
      bool checkpointUnavailable = false;
      try {
        checkpoint = await widget.checkpointStore?.read(identity.email);
      } catch (_) {
        checkpointUnavailable = true;
      }
      if (!mounted) return;
      setState(() {
        _identity = identity;
        _lastCompleteScan = checkpoint;
        _checkpointUnavailable = checkpointUnavailable;
        _useCheckpoint = GmailScanCheckpointStore.daysSince(checkpoint, DateTime.now()) != null;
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

  Future<void> _resetCheckpoint() async {
    final identity = _identity;
    final storage = widget.checkpointStore;
    if (identity == null || storage == null || _isBusy) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Inizia un nuovo ciclo di controllo?'),
        content: const Text('Il vecchio intervallo non sarà recuperato automaticamente. Verrà dimenticato solo il punto di ripresa locale; account e decisioni restano salvati.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Nuovo ciclo')),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      await storage.reset(identity.email);
      if (mounted) setState(() { _lastCompleteScan = null; _useCheckpoint = false; _checkpointUnavailable = false; });
    } catch (_) {
      if (mounted) setState(() { _message = 'Impossibile reimpostare il punto di ripresa.'; _isError = true; });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _scanGmail() async {
    final scan = widget.onScanGmail;
    final identity = _identity;
    if (scan == null || identity == null || _gmailGrant == null || _isBusy) return;
    final startedAt = DateTime.now();
    final recentDays = GmailScanCheckpointStore.daysSince(_lastCompleteScan, startedAt);
    final periodDays = _useCheckpoint ? recentDays : _periodDays;
    if (periodDays == null) {
      setState(() {
        _useCheckpoint = false;
        _message = 'Il periodo dall’ultimo controllo è troppo lungo. Scegli un intervallo manuale.';
        _isError = true;
      });
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Avviare la scansione Gmail?'),
        content: Text(
          'La scansione esaminerà al massimo $_requestedMessageLimit messaggi degli ultimi $periodDays giorni, in tutta la casella Gmail: posta in arrivo, archivio ed etichette, inclusi Spam e Cestino. '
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
      final result = await scan(identity.email, _requestedMessageLimit, periodDays, (progress) {
        if (mounted) setState(() => _scanProgress = progress);
      });
      DateTime? checkpoint = _lastCompleteScan;
      bool checkpointUnavailable = _checkpointUnavailable;
      if (result != null && widget.checkpointStore != null) {
        try {
          checkpoint = await widget.checkpointStore!.record(identity.email, startedAt, result);
          checkpointUnavailable = false;
        } catch (_) {
          checkpointUnavailable = true;
        }
      }
      if (!mounted) return;
      setState(() {
        _scanResult = result;
        _lastCompleteScan = checkpoint;
        _checkpointUnavailable = checkpointUnavailable;
        if (result != null && checkpoint != null && !checkpointUnavailable) {
          _useCheckpoint = GmailScanCheckpointStore.daysSince(checkpoint, DateTime.now()) != null;
        }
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
        _lastCompleteScan = null;
        _useCheckpoint = false;
        _checkpointUnavailable = false;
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
          label: Text(_isBusy ? 'Verifica in corso…' : 'Verifica email'),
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
                      label: const Text('Consenti lettura Gmail'),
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
                        Expanded(child: Text('Consenso Gmail verificato')),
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
                    if (_lastCompleteScan case final checkpoint?) ...[
                      Text('Ultimo controllo completo del periodo: ${checkpoint.toLocal().toIso8601String().substring(0, 10)}'),
                      Text(GmailScanCheckpointStore.reviewDue(checkpoint, DateTime.now())
                          ? 'È il momento di un nuovo controllo.'
                          : 'Prossimo controllo consigliato: ${checkpoint.add(const Duration(days: 7)).toLocal().toIso8601String().substring(0, 10)}'),
                      if (GmailScanCheckpointStore.daysSince(checkpoint, DateTime.now()) == null)
                        TextButton(onPressed: _isBusy ? null : _resetCheckpoint,
                            child: const Text('Inizia un nuovo ciclo')),
                      const SizedBox(height: 8),
                    ],
                    if (_checkpointUnavailable)
                      const Text('Storico controlli non disponibile. Puoi comunque scansionare un intervallo manuale.'),
                    const Text('Periodo da analizzare'),
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      if (GmailScanCheckpointStore.daysSince(_lastCompleteScan, DateTime.now()) case final recentDays?)
                        ChoiceChip(label: Text('Dall’ultimo controllo ($recentDays g)'),
                          selected: _useCheckpoint, onSelected: _isBusy ? null : (_) => setState(() => _useCheckpoint = true)),
                      for (final days in [7, 30, 90, 365])
                        ChoiceChip(label: Text('$days giorni'), selected: !_useCheckpoint && _periodDays == days,
                          onSelected: _isBusy ? null : (_) => setState(() { _periodDays = days; _useCheckpoint = false; })),
                    ]),
                    const SizedBox(height: 12),
                    const Text('Numero massimo di email'),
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
                    const Text('Dall’ultimo controllo usa un intervallo con un giorno di sovrapposizione. Se il risultato è parziale, non aggiorna il punto di ripresa. Per errori di quota prova 25 email.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('gmail-sender-scan-button'),
                      onPressed: _isBusy || widget.onScanGmail == null ? null : _scanGmail,
                      icon: const Icon(Icons.manage_search),
                      label: const Text('Avvia scansione Gmail'),
                    ),
                    if (_scanResult != null) ...[
                      if (_scanResult!.truncated)
                        const Text('Controllo parziale: il punto di ripresa non avanza.'),
                      const SizedBox(height: 12),
                      Text('Email analizzate: ${_scanResult!.scannedMessageCount}${_scanResult!.truncated ? ' (limite raggiunto)' : ''}'),
                      Text('Servizi riconosciuti: ${_scanResult!.recognizedServiceCount} · Domini da verificare: ${_scanResult!.unclassifiedDomainCount}'),
                      Text('Da decidere in questo campione: ${_scanResult!.decisionFindings.length}'),
                      const Text('Apri Account per vedere solo le decisioni ancora da prendere.'),
                    ],
                    OutlinedButton.icon(
                      key: const Key('gmail-revoke-access-button'),
                      onPressed: _isBusy || widget.onRevokeGmail == null
                          ? null
                          : _revokeGmailAccess,
                      icon: const Icon(Icons.block_outlined),
                      label: const Text('Revoca accesso Gmail'),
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
                    label: const Text('Disconnetti Google'),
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
                        label: const Text('Aggiungi URL'),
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
                Expanded(child: Text(failed ? 'Scansione interrotta' : 'Scansione in corso',
                    style: Theme.of(context).textTheme.titleMedium)),
                const SizedBox(width: 8),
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

/// Open only a deliberately chosen destination. Failure is reported to caller.
Future<bool> _openExternalLink(ExternalLinkLauncher launcher, Uri uri) async {
  for (final mode in [LaunchMode.externalApplication, LaunchMode.platformDefault]) {
    try {
      if (await launcher(uri, mode)) return true;
    } catch (_) {
      // Try the platform's default handler before reporting failure.
    }
  }
  return false;
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({
    required this.onOpenScan,
    this.linkLauncher = _defaultExternalLinkLauncher,
    super.key,
  });

  final VoidCallback onOpenScan;
  final ExternalLinkLauncher linkLauncher;

  Future<void> _open(BuildContext context, String url) async {
    final opened = await _openExternalLink(linkLauncher, Uri.parse(url));
    if (context.mounted && !opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile aprire il collegamento. Riprova nel browser.')),
      );
    }
  }

  Widget _tool(BuildContext context, {required IconData icon, required String title,
      required String description, required String action, required VoidCallback onPressed,
      String? guideUrl, Key? buttonKey}) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: _DfcPalette.cyan),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
        ]),
        const SizedBox(height: 8),
        Text(description),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton(
          key: buttonKey, onPressed: onPressed, child: Text(action),
        )),
        if (guideUrl != null)
          TextButton(onPressed: () => _open(context, guideUrl), child: const Text('Istruzioni ufficiali')),
      ],
    )),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Altri strumenti di pulizia', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      _tool(context, icon: Icons.link_off, title: 'Accessi con Google',
        description: 'Controlla le app e i siti collegati al tuo Account Google. Puoi revocare un collegamento, ma questo non elimina l’account del servizio.',
        action: 'Gestisci accessi Google', buttonKey: const Key('google-connections-tool'),
        onPressed: () => _open(context, 'https://myaccount.google.com/linkedapps')),
      const SizedBox(height: 10),
      _tool(context, icon: Icons.mail_outline, title: 'Newsletter e iscrizioni',
        description: 'In Gmail, apri Altro > Gestisci abbonamenti, se disponibile. Controlla la casella e disiscriviti dalle comunicazioni che non vuoi ricevere.',
        action: 'Apri Gmail', buttonKey: const Key('newsletter-tool'),
        guideUrl: 'https://support.google.com/mail/answer/15621070?hl=it',
        onPressed: () => _open(context, 'https://mail.google.com/')),
      const SizedBox(height: 10),
      _tool(context, icon: Icons.public, title: 'Esposizione pubblica e cronologia',
        description: 'Cerca il tuo indirizzo verificato sul web oppure importa la cronologia per trovare altri indizi. Una visita non dimostra l’esistenza di un account.',
        action: 'Apri scansione', buttonKey: const Key('public-discovery-tool'),
        onPressed: onOpenScan),
      const SizedBox(height: 10),
      const Card(child: ExpansionTile(
        title: Text('Privacy dei tuoi dati'),
        children: [
          ListTile(leading: Icon(Icons.lock_outline), title: Text('Gmail in sola lettura'),
            subtitle: Text('Non inviamo né cancelliamo email. Revoca l’autorizzazione dalla pagina Scansione.')),
          ListTile(leading: Icon(Icons.storage_outlined), title: Text('Risultati locali'),
            subtitle: Text('Gli indizi e le tue decisioni sono salvati sul dispositivo.')),
          ListTile(leading: Icon(Icons.delete_outline), title: Text('Chiusura account'),
            subtitle: Text('Apriamo il sito del servizio. Conferma la rimozione soltanto quando è realmente completata.')),
        ],
      )),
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
