import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/app_database.dart' hide AccountFinding;
import '../../data/account_finding_repository.dart';
import '../../domain/account_finding.dart';
import '../../domain/account_quality.dart';
import '../../data/erasure_repository.dart';
import '../../domain/smart_eraser/erasure.dart';

class ErasurePage extends StatefulWidget {
  const ErasurePage({required this.repository, this.initialDomain, this.initialQueue = false, super.key});

  final ErasureRepository repository;
  final String? initialDomain;
  final bool initialQueue;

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
            if (finding.primaryDomain.toLowerCase().trim() == widget.initialDomain?.toLowerCase().trim() && finding.id != null) {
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
    return _findings.where((f) => f.id != null &&
        canQueueFinding(f) &&
        queued.add(serviceGroupKey(f.primaryDomain))).toList();
  }

  ErasureRecipe _recipeFor(AccountFinding finding) {
    final domain = finding.primaryDomain.toLowerCase().trim();
    for (final recipe in _recipes) {
      if (recipe.domain == domain) return recipe;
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
              Text('• ${finding.serviceName}${_recipeFor(finding).highImpact ? " — verifica dati e acquisti" : ""}'),
            const SizedBox(height: 12),
            Text('$supported procedure ufficiali disponibili; ${selected.length - supported} da verificare.'),
            const Text('DFC avvia una coda guidata e apre il primo percorso ufficiale disponibile. Accessi, conferme e invio delle richieste restano sul sito.'),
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
      final routes = selected.map(_recipeFor).where((recipe) =>
          recipe.hasOfficialGuide && newJobs.any((job) => job.domain == recipe.domain)).toList();
      if (routes.isNotEmpty) {
        await _guide(routes.firstWhere((recipe) => recipe.action != null,
            orElse: () => routes.first));
      }
    } catch (_) {
      _message('Non è stato possibile avviare le procedure. Riprova.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _guide(ErasureRecipe recipe) async {
    if (isProtectedAccountDomain(recipe.domain) || !recipe.hasOfficialGuide) return;
    try {
      if (!await launchUrl(recipe.startUri, mode: LaunchMode.externalApplication)) {
        _message('Browser non disponibile. Riprova dalla coda.');
      }
    } catch (_) {
      _message('Browser non disponibile. Riprova dalla coda.');
    }
  }

  Future<void> _findPrivacyChannel(ErasureRecipe recipe) async {
    if (isProtectedAccountDomain(recipe.domain)) return;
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

  Future<void> _checkEmail() async {
    String subject = '';
    final signal = await showDialog<EmailSignal>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Controlla una conferma email'),
        content: TextField(
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'Solo oggetto, senza link o codici'),
          onChanged: (value) => subject = value,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, classifyErasureSubject(subject)),
            child: const Text('Analizza')),
        ],
      ),
    );
    if (signal == null) return;
    _message(switch (signal) {
      EmailSignal.confirmation => 'Possibile conferma; verifica il mittente.',
      EmailSignal.cancellationUndo => 'Possibile annullamento: non aprire automaticamente.',
      EmailSignal.received => 'Possibile ricevuta, esito non verificato.',
      EmailSignal.completion => 'Possibile esito; verifica personalmente.',
      EmailSignal.unknown => 'Indizio non riconosciuto.',
    });
  }

  Future<void> _transition(ErasureJob job, ErasureRecipe recipe, ErasureState state) async {
    final target = await showDialog<ErasureState>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Registra esito osservato'),
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Seleziona solo ciò che hai verificato personalmente. Non costituisce prova indipendente di DFC.'),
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
        title: const Text('Rimuovere lo storico locale?'),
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
                      const Text('Seleziona gli account che riconosci. Gli indizi deboli richiedono prima una conferma in Account. Google è protetto.'),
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
                            title: Text(finding.serviceName),
                            subtitle: Text('${finding.primaryDomain} · ${finding.status == FindingStatus.confirmed ? "Confermato" : "Da verificare"}\n${_recipeFor(finding).hasOfficialGuide ? (_recipeFor(finding).action != null ? "Accesso diretto" : "Guida ufficiale") : "Canale privacy da verificare"}${_recipeFor(finding).highImpact ? " · attenzione ai dati" : ""}'),
                            isThreeLine: true,
                          ),
                        ),
                    ] else ...[
                      Text('Coda di cancellazione', style: Theme.of(context).textTheme.headlineSmall),
                      const Text('Apri una procedura alla volta, completa i passaggi sul sito e registra l’esito. Nessuna cancellazione è dichiarata senza riscontro.'),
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
                      const SizedBox(height: 12),
                      OutlinedButton.icon(onPressed: _checkEmail, icon: const Icon(Icons.mail_outline), label: const Text('Controlla conferma email')),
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
    final matches = _recipes.where((recipe) => recipe.domain == job.domain && recipe.version == job.recipeVersion);
    final matchingFindings = _findings.where((f) => f.primaryDomain.toLowerCase().trim() == job.domain);
    final recipe = matches.isNotEmpty ? matches.first : job.recipeVersion == 0
        ? ErasureRecipe.unlisted(job.domain, matchingFindings.isEmpty ? job.domain : matchingFindings.first.serviceName)
        : null;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(recipe?.name ?? job.domain, style: Theme.of(context).textTheme.titleMedium),
          Text(job.domain),
          if (recipe != null && !recipe.hasOfficialGuide) const Text('Procedura ufficiale da verificare.'),
          Chip(label: Text(state.label)),
          if (job.dueAt != null) Text('Promemoria indicativo: ${job.dueAt!.toLocal().toString().split(' ').first}. Non prova la cancellazione.'),
          if (isProtectedAccountDomain(job.domain)) const Text('Account protetto: procedura bloccata. Puoi conservare o rimuovere lo storico locale.'),
          if (recipe == null) const Text('Procedura da riesaminare.'),
          if (state == ErasureState.waitingProvider || state == ErasureState.privacyPending)
            const Text('Non riaccedere all’account in attesa: potresti annullare la cancellazione.'),
          Wrap(spacing: 8, children: [
            if (recipe != null && !state.terminal && !isProtectedAccountDomain(job.domain)) ...[
              if (state != ErasureState.waitingProvider && state != ErasureState.privacyPending)
                OutlinedButton(
                  onPressed: () => recipe.hasOfficialGuide ? _guide(recipe) : _findPrivacyChannel(recipe),
                  child: Text(recipe.hasOfficialGuide ? (recipe.action != null ? 'Apri procedura' : 'Apri guida') : 'Cerca canale ufficiale'),
                ),
              FilledButton(onPressed: () => _transition(job, recipe, state), child: const Text('Registra esito')),
              if (state != ErasureState.waitingProvider)
                TextButton(onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: privacyDraft(recipe)));
                  _message('Bozza copiata. Nessuna email inviata.');
                }, child: const Text('Bozza GDPR')),
            ],
            TextButton(onPressed: () => _history(job), child: const Text('Storico')),
            TextButton(onPressed: () => _forget(job), child: const Text('Rimuovi dati locali')),
          ]),
        ]),
      ),
    );
  }
}
