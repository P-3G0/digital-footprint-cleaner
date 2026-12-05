import 'package:flutter/material.dart';

import 'data/account_finding_repository.dart';
import 'data/app_database.dart' hide AccountFinding;
import 'domain/account_finding.dart';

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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F8FC),
      ),
      home: HomeShell(repository: repository),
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

  @override
  void initState() {
    super.initState();
    _pages = [
      const DashboardPage(),
      AccountsPage(repository: widget.repository),
      const ScanPage(),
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
            backgroundColor: Colors.white,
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

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Riprendi il controllo della tua impronta digitale.',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          'Individua i servizi online collegati alla tua casella email. '
          'I dati di questa anteprima sono dimostrativi.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        const Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            MetricCard(
              title: 'Account individuati',
              value: '—',
              icon: Icons.language,
              note: 'In attesa della prima scansione',
            ),
            MetricCard(
              title: 'Da verificare',
              value: '—',
              icon: Icons.fact_check_outlined,
              note: 'Nessun dato ancora disponibile',
            ),
            MetricCard(
              title: 'Rischi rilevati',
              value: '—',
              icon: Icons.shield_outlined,
              note: 'Analisi non ancora eseguita',
            ),
          ],
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Inizia in sicurezza',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text(
                  'La connessione a Gmail non è ancora attiva. '
                  'Quando sarà implementata, autorizzerai l’accesso '
                  'tramite Google e potrai avviare la scansione.',
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Icon(Icons.privacy_tip_outlined),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Progettato con approccio local-first: '
                        'i contenuti delle email non devono essere inviati '
                        'al nostro server.',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.note,
    super.key,
  });

  final String title;
  final String value;
  final IconData icon;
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
              Icon(icon, size: 28),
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
  const AccountsPage({required this.repository, super.key});

  final AccountFindingRepository repository;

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
        if (_loadError != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_loadError!),
            ),
          ),
        const SizedBox(height: 6),
        const Text('I risultati sono salvati localmente su questo dispositivo. La connessione Gmail non è ancora attiva.'),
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
            child: Text('Nessun servizio individuato. Avvia una scansione quando Gmail sarà collegato.'),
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
  });

  final AccountFinding finding;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (finding.status) {
      FindingStatus.needsReview => 'Da verificare',
      FindingStatus.confirmed => 'Confermato',
      FindingStatus.dismissed => 'Escluso',
    };
    final statusColor = switch (finding.status) {
      FindingStatus.needsReview => Colors.orange,
      FindingStatus.confirmed => Colors.green,
      FindingStatus.dismissed => Colors.grey,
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
            Text('Affidabilità indicativa: ${(finding.confidence * 100).round()}%'),
            const SizedBox(height: 8),
            Text('Evidenze: ${finding.evidence.length}'),
            for (final evidence in finding.evidence)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• ${evidence.description}'),
              ),
            const SizedBox(height: 12),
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
            ]),
          ],
        ),
      ),
    );
  }
}

class ScanPage extends StatelessWidget {
  const ScanPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
        icon: Icons.manage_search,
        title: 'Scansione email',
        description:
            'La connessione Gmail e la scansione saranno aggiunte dopo '
            'la verifica tecnica del flusso OAuth su ogni piattaforma.',
      );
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
