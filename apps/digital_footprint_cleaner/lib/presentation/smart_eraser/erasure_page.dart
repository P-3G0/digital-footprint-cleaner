import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/app_database.dart' hide AccountFinding;
import '../../data/account_finding_repository.dart';
import '../../domain/account_finding.dart';
import '../../domain/account_quality.dart';
import '../../data/erasure_repository.dart';
import '../../domain/smart_eraser/erasure.dart';
import '../../domain/smart_eraser/erasure_mail_monitor.dart';

class ErasurePage extends StatefulWidget {
  const ErasurePage({required this.repository, this.initialDomain, this.initialQueue = false, this.monitorMail, this.verifiedEmail, super.key});

  final ErasureRepository repository;
  final String? initialDomain;
  final bool initialQueue;
  final ErasureMailMonitor? monitorMail;
  final String? Function()? verifiedEmail;

  @override
  State<ErasurePage> createState() => _ErasurePageState();
}

class _ErasurePageState extends State<ErasurePage> {
  List<ErasureRecipe> _recipes = [];
  List<ErasureJob> _jobs = [];
  bool _busy = true;
  String? _error;
  String _query = '';
  String _filter = 'all';
  List<AccountFinding> _findings = [];
  final Set<int> _selected = {};
  bool _showQueue = false;
  bool _saving = false;
  bool _initialized = false;
  bool _checkingMail = false;
  ErasureMailReport? _mailReport;
  final Set<int> _opened = {};

  @override
  void initState() {
    super.initState();
    _showQueue = widget.initialQueue;
    _reload();
  }

  Future<void> _reload() async {
    try {
      final recipes = await loadErasureCatalog();
      final jobs = await widget.repository.list();
      final findings = await DriftAccountFindingRepository(widget.repository.database).getAll();
      if (!mounted) return;
      setState(() {
        _recipes = recipes;
        _jobs = jobs;
        _findings = findings;
        if (!_initialized && widget.initialDomain != null) {
          for (final finding in _eligible) {
            if (serviceGroupKey(finding.primaryDomain) == serviceGroupKey(widget.initialDomain!) && finding.id != null) {
              _selected.add(finding.id!);
            }
          }
        }
        _initialized = true;
        _selected.retainAll(_eligible.map((f) => f.id).whereType<int>().toSet());
        _busy = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() {
        _error = 'Impossibile caricare il catalogo o la coda locale.';
        _busy = false;
      });
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  List<AccountFinding> get _eligible {
    final queued = _jobs.map((j) => serviceGroupKey(j.domain)).toSet();
    final candidates = _findings.where((f) => f.id != null && canQueueFinding(f)).toList()
      ..sort((a, b) {
        final knownA = _recipeFor(a).hasOfficialGuide ? 1 : 0;
        final knownB = _recipeFor(b).hasOfficialGuide ? 1 : 0;
        final knownOrder = knownB.compareTo(knownA);
        if (knownOrder != 0) return knownOrder;
        final confirmedA = a.status == FindingStatus.confirmed ? 1 : 0;
        final confirmedB = b.status == FindingStatus.confirmed ? 1 : 0;
        final confirmedOrder = confirmedB.compareTo(confirmedA);
        return confirmedOrder != 0 ? confirmedOrder : b.confidence.compareTo(a.confidence);
      });
    return candidates.where((f) => queued.add(serviceGroupKey(f.primaryDomain))).toList();
  }

  ErasureRecipe _recipeFor(AccountFinding finding) {
    final domain = finding.primaryDomain.toLowerCase().trim();
    for (final recipe in _recipes) {
      if (recipe.domain == domain || recipe.domain == serviceGroupKey(domain)) return recipe;
    }
    return ErasureRecipe.unlisted(domain, finding.serviceName);
  }

  Future<void> _startBatch() async {
    if (_saving) return;
    final selected = _eligible.where((f) => _selected.contains(f.id)).toList();
    if (selected.isEmpty) return;
    final supported = selected.where((f) => _recipeFor(f).hasOfficialGuide).length;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Avvia eliminazione di ${selected.length} servizi?'),
        content: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Confermando dichiari che sono account tuoi e che accetti il rischio di perdere dati, acquisti o accessi. Controlla prima eventuali abbonamenti.'),
            const SizedBox(height: 12),
            for (final finding in selected)
              Text('• ${catalogServiceFor(finding.primaryDomain)?.name ?? finding.serviceName}${_recipeFor(finding).highImpact ? " — verifica dati e acquisti" : ""}'),
            const SizedBox(height: 12),
            Text('$supported procedure ufficiali disponibili; ${selected.length - supported} da verificare.'),
            const Text('DFC prepara le procedure e apre il primo percorso ufficiale disponibile. Non invia richieste né cancella account da solo. Completa sul sito soltanto i passaggi richiesti.'),
          ],
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Conferma e avvia')),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final ids = await widget.repository.prepareFindings(selected, _recipes,
          ownershipConfirmed: true, impactAcknowledged: true);
      await _reload();
      if (!mounted) return;
      setState(() {
        _selected.clear();
        _showQueue = true;
        _filter = 'all';
      });
      _message('${ids.length} procedure aggiunte. Nessun account è ancora cancellato.');
      final newJobs = _jobs.where((job) => ids.contains(job.id));
      final routes = newJobs.where((job) => _recipeForJob(job)?.hasOfficialGuide == true).toList();
      if (routes.isNotEmpty) await _openJob(routes.first);
    } catch (_) {
      _message('Non è stato possibile avviare le procedure. Riprova.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _guide(ErasureRecipe recipe) async {
    if (isProtectedAccountDomain(recipe.domain) || !recipe.hasOfficialGuide) return false;
    try {
      if (!await launchUrl(recipe.startUri, mode: LaunchMode.externalApplication)) {
        _message('Browser non disponibile. Riprova dalla coda.');
        return false;
      }
      return true;
    } catch (_) {
      _message('Browser non disponibile. Riprova dalla coda.');
      return false;
    }
  }

  ErasureRecipe? _recipeForJob(ErasureJob job) {
    final matches = _recipes.where((recipe) => recipe.domain == job.domain && recipe.version == job.recipeVersion);
    if (matches.isNotEmpty) return matches.first;
    if (job.recipeVersion != 0) return null;
    final findings = _findings.where((f) => f.primaryDomain.toLowerCase().trim() == job.domain);
    return ErasureRecipe.unlisted(job.domain, findings.isEmpty ? job.domain : findings.first.serviceName);
  }

  Future<void> _openJob(ErasureJob job) async {
    final recipe = _recipeForJob(job);
    if (recipe == null || !recipe.hasOfficialGuide) return;
    if (await _guide(recipe) && mounted) setState(() => _opened.add(job.id));
  }

  ErasureJob? get _nextJob {
    for (final job in _jobs) {
      if (job.state == ErasureState.prepared.name && !_opened.contains(job.id) &&
          !isProtectedAccountDomain(job.domain) && _recipeForJob(job)?.hasOfficialGuide == true) return job;
    }
    return null;
  }

  Future<void> _findPrivacyChannel(ErasureRecipe recipe) async {
    if (isProtectedAccountDomain(recipe.domain) || hasAnomalousRepeatedHost(recipe.domain)) return;
    final uri = Uri.https('www.google.com', '/search', {
      'q': '${recipe.domain} official privacy delete account',
    });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _message('Browser non disponibile.');
      }
    } catch (_) {
      _message('Browser non disponibile.');
    }
  }

  Map<String, DateTime> get _monitorTargets => buildMonitorTargets(
    jobs: _jobs.map((job) => (domain: job.domain, version: job.recipeVersion,
      consentAt: job.consentAt, state: ErasureState.values.byName(job.state))),
    catalog: _recipes,
  );

  Future<void> _checkEmail() async {
    final monitor = widget.monitorMail;
    final targets = _monitorTargets;
    if (_checkingMail || monitor == null || targets.isEmpty) return;
    setState(() { _checkingMail = true; _mailReport = null; });
    try {
      final result = await monitor(targets);
      if (!mounted) return;
      if (result == null) {
        _message('Controllo annullato. Nessuno stato modificato.');
      } else {
        setState(() => _mailReport = result);
      }
    } on StateError {
      _message('Prima verifica il tuo account Google e autorizza Gmail nella sezione Scansione.');
    } catch (_) {
      _message('Controllo Gmail non riuscito. Riprova. Nessuno stato modificato.');
    } finally {
      if (mounted) setState(() => _checkingMail = false);
    }
  }

  Future<void> _transition(ErasureJob job, ErasureRecipe recipe, ErasureState state) async {
    final target = await showDialog<ErasureState>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Che cosa è successo sul sito?'),
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Scegli solo il passaggio che hai completato realmente. Non viene inviata alcuna richiesta da questo menu.'),
          ),
          for (final option in ErasureState.values.where((to) => canTransition(state, to)))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, option),
              child: Text(option.label),
            ),
        ],
      ),
    );
    if (target == null || !mounted) return;
    try {
      await widget.repository.transition(job.id, target, recipe,
          userAttested: true, expectedState: state);
      await _reload();
    } catch (_) {
      _message('Impossibile aggiornare la richiesta.');
    }
  }

  Future<void> _history(ErasureJob job) async {
    final events = await widget.repository.history(job.id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Storico locale'),
        content: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final event in events)
              ListTile(
                title: Text(ErasureState.values.byName(event.state).label),
                subtitle: Text(event.createdAt.toLocal().toString()),
              ),
          ],
        )),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Chiudi'))],
      ),
    );
  }

  Future<void> _forget(ErasureJob job) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rimuovere la procedura dalla coda?'),
        content: const Text('Non annulla una richiesta già inviata al sito e non modifica il suo account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Rimuovi')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await widget.repository.forget(job.id);
      await _reload();
    } catch (_) {
      _message('Impossibile rimuovere lo storico.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final eligible = _eligible;
    final visible = eligible.where((f) =>
        f.serviceName.toLowerCase().contains(_query.toLowerCase()) ||
        f.primaryDomain.toLowerCase().contains(_query.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Smart Eraser')),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!),
                  TextButton(onPressed: _reload, child: const Text('Riprova')),
                ]))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SegmentedButton<bool>(
                      segments: [
                        const ButtonSegment(value: false, label: Text('Seleziona'), icon: Icon(Icons.checklist)),
                        ButtonSegment(value: true, label: Text('Coda (${_jobs.length})'), icon: const Icon(Icons.schedule)),
                      ],
                      selected: {_showQueue},
                      onSelectionChanged: _saving ? null : (values) => setState(() => _showQueue = values.single),
                    ),
                    const SizedBox(height: 20),
                    if (!_showQueue) ...[
                      Text('Account da eliminare', style: Theme.of(context).textTheme.headlineSmall),
                      const Text('Seleziona soltanto gli account che riconosci come tuoi. I siti senza procedura ufficiale restano da verificare. Google è protetto.'),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(labelText: 'Cerca servizio', prefixIcon: Icon(Icons.search)),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                      Row(children: [
                        Expanded(child: Text('${_selected.length} selezionati')),
                        TextButton(
                          onPressed: _saving || visible.isEmpty ? null : () => setState(() {
                            final ids = visible.map((f) => f.id!).toSet();
                            if (_selected.containsAll(ids)) {
                              _selected.removeAll(ids);
                            } else {
                              _selected.addAll(ids);
                            }
                          }),
                          child: Text(visible.isNotEmpty && visible.every((f) => _selected.contains(f.id))
                              ? 'Deseleziona visibili' : 'Seleziona tutti'),
                        ),
                      ]),
                      if (eligible.isEmpty)
                        const Card(child: Padding(padding: EdgeInsets.all(16),
                          child: Text('Nessun account selezionabile. Conferma gli account che riconosci nella lista Account.'))),
                      for (final finding in visible)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: CheckboxListTile(
                            key: ValueKey('erase-select-${finding.id}'),
                            value: _selected.contains(finding.id),
                            onChanged: _saving ? null : (checked) => setState(() {
                              if (checked == true) {
                                _selected.add(finding.id!);
                              } else {
                                _selected.remove(finding.id);
                              }
                            }),
                            title: Text(catalogServiceFor(finding.primaryDomain)?.name ?? finding.serviceName),
                            subtitle: Text('${serviceGroupKey(finding.primaryDomain)} · ${finding.status == FindingStatus.confirmed ? "Riconosciuto da te" : "Account probabile"}\n${_recipeFor(finding).hasOfficialGuide ? (_recipeFor(finding).action != null ? "Accesso diretto" : "Guida ufficiale") : "Canale privacy da verificare"}${_recipeFor(finding).highImpact ? " · attenzione ai dati" : ""}'),
                            isThreeLine: true,
                          ),
                        ),
                    ] else ...[
                      Text('Coda di cancellazione', style: Theme.of(context).textTheme.headlineSmall),
                      const Text('DFC apre i canali ufficiali. Completa solo le richieste indispensabili sul sito. Nessun account è indicato come cancellato senza riscontro.'),
                      const SizedBox(height: 12),
                      if (_nextJob case final next?)
                        FilledButton.icon(
                          onPressed: _saving || _checkingMail ? null : () => _openJob(next),
                          icon: const Icon(Icons.open_in_new),
                          label: Text('Apri prossimo sito: ${_recipeForJob(next)!.name}'),
                        ),
                      if (_monitorTargets.isNotEmpty) ...[
                        OutlinedButton.icon(
                          onPressed: widget.monitorMail == null || _checkingMail || _saving ? null : _checkEmail,
                          icon: const Icon(Icons.mail_outline),
                          label: Text(_checkingMail ? 'Controllo Gmail in corso…' : 'Cerca risposte in Gmail'),
                        ),
                        if (widget.monitorMail == null) const Text('Il controllo Gmail è disponibile su Android.'),
                        if (_mailReport case final report?)
                          Card(child: Padding(padding: const EdgeInsets.all(12),
                            child: Text('${report.checkedMessages} email pertinenti controllate · ${report.hints.length} possibili risposte. '
                              '${report.partial ? "Controllo parziale. " : ""}Nessuna prova automatica di cancellazione.'))),
                      ],
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, children: [
                        for (final filter in {'all': 'Tutti', 'open': 'In corso', 'closed': 'Conclusi'}.entries)
                          ChoiceChip(label: Text(filter.value), selected: _filter == filter.key,
                            onSelected: (_) => setState(() => _filter = filter.key)),
                      ]),
                      if (_jobs.isEmpty) const Padding(padding: EdgeInsets.all(12),
                          child: Text('Non ci sono ancora procedure. Torna a Seleziona.')),
                      for (final job in _jobs.where((j) => _filter == 'all' ||
                          (_filter == 'closed') == ErasureState.values.byName(j.state).terminal))
                        _jobCard(job),

                    ],
                  ],
                ),
      bottomNavigationBar: !_busy && _error == null && !_showQueue
          ? SafeArea(child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                key: const Key('start-batch-erasure'),
                onPressed: _selected.isEmpty || _saving ? null : _startBatch,
                icon: _saving
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_sweep_outlined),
                label: Text(_saving ? 'Preparazione in corso…' : 'Avvia eliminazione (${_selected.length})'),
              ),
            ))
          : null,
    );
  }

  Widget _jobCard(ErasureJob job) {
    final state = ErasureState.values.byName(job.state);
    final blocked = isProtectedAccountDomain(job.domain) || hasAnomalousRepeatedHost(job.domain);
    final recipe = _recipeForJob(job);
    final hints = (_mailReport?.hints ?? const <ErasureMailHint>[]).where((hint) =>
        serviceGroupKey(hint.domain) == serviceGroupKey(job.domain) && !hint.receivedAt.isBefore(job.consentAt)).toList();
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(recipe?.name ?? job.domain, style: Theme.of(context).textTheme.titleMedium),
          Text(job.domain),
          if (recipe != null && !recipe.hasOfficialGuide) const Text('Sito non verificato: nessuna richiesta inviata da DFC.'),
          if (_opened.contains(job.id) && state == ErasureState.prepared) const Text('Pagina aperta — devi ancora completare la procedura sul sito.'),
          for (final hint in hints)
            Text('${hint.label} · ${hint.receivedAt.toLocal().toString().split(" ").first}. Verifica il mittente in Gmail.'),
          Chip(label: Text(state.label)),
          if (job.dueAt != null) Text('Promemoria indicativo: ${job.dueAt!.toLocal().toString().split(' ').first}. Non prova la cancellazione.'),
          if (blocked) const Text('Account protetto o dominio anomalo: procedura bloccata. Nessuna azione esterna. Puoi rimuovere lo storico locale.'),
          if (recipe == null) const Text('Procedura da riesaminare.'),
          if (state == ErasureState.waitingProvider || state == ErasureState.privacyPending)
            const Text('Non riaccedere all’account in attesa: potresti annullare la cancellazione.'),
          Wrap(spacing: 8, children: [
            if (recipe != null && !state.terminal && !blocked) ...[
              if (state != ErasureState.waitingProvider && state != ErasureState.privacyPending)
                OutlinedButton(
                  onPressed: () => recipe.hasOfficialGuide ? _openJob(job) : _findPrivacyChannel(recipe),
                  child: Text(recipe.hasOfficialGuide ? (recipe.action != null ? 'Apri procedura' : 'Apri guida') : 'Cerca canale ufficiale'),
                ),
              FilledButton(onPressed: () => _transition(job, recipe, state), child: const Text('Aggiorna stato')),
              if (state == ErasureState.prepared && recipe.privacyContact != null)
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = privacyComposerUri(recipe, verifiedEmail: widget.verifiedEmail?.call());
                    if (uri == null) return;
                    try {
                      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                        _message('Bozza aperta: controlla il destinatario e inviala tu. Nessuna richiesta inviata da DFC.');
                      } else {
                        _message('Client email non disponibile. Usa il modulo ufficiale.');
                      }
                    } catch (_) {
                      _message('Client email non disponibile. Usa il modulo ufficiale.');
                    }
                  },
                  icon: const Icon(Icons.mail_outline), label: const Text('Prepara richiesta privacy'),
                ),
              if (state != ErasureState.waitingProvider)
                TextButton(onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: privacyDraft(recipe)));
                  _message('Bozza copiata. Nessuna email inviata.');
                }, child: const Text('Copia richiesta privacy')),
            ],
            TextButton(onPressed: () => _history(job), child: const Text('Storico')),
            TextButton(onPressed: () => _forget(job), child: const Text('Rimuovi dalla coda')),
          ]),
        ]),
      ),
    );
  }
}
