import 'package:flutter/material.dart';

void main() {
  runApp(const DigitalFootprintCleanerApp());
}

class DigitalFootprintCleanerApp extends StatelessWidget {
  const DigitalFootprintCleanerApp({super.key});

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
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const _pages = <Widget>[
    DashboardPage(),
    AccountsPage(),
    ScanPage(),
    PrivacyPage(),
  ];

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

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
        icon: Icons.language,
        title: 'Account trovati',
        description:
            'Qui verranno mostrati i servizi individuati, con stato, '
            'categoria, evidenze e collegamenti per gestirli.',
      );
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
