import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/app_database.dart';
import '../../data/erasure_repository.dart';
import '../../domain/smart_eraser/erasure.dart';

class ErasurePage extends StatefulWidget {
  const ErasurePage({required this.repository, this.initialDomain, super.key});

  final ErasureRepository repository;
  final String? initialDomain;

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

  @override
  void initState() {
    super.initState();
    _query = widget.initialDomain ?? '';
    _reload();
  }

  Future<void> _reload() async {
    try {
      final recipes = await loadErasureCatalog();
      final jobs = await widget.repository.list();
      if (!mounted) return;
      setState(() {
        _recipes = recipes;
        _jobs = jobs;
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

  Future<void> _prepare(ErasureRecipe recipe) async {
    String alias = '';
    final selected = await showDialog<String>(
      context: context,
      builder: (context) {
        bool owned = false;
        bool impact = false;
        return StatefulBuilder(builder: (context, change) {
          return AlertDialog(
            title: Text('Prepara: ${recipe.name}'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(recipe.procedure),
                if (recipe.highImpact)
                  const Text('Attenzione: potresti perdere contenuti, acquisti o dati. Esporta ciò che vuoi conservare.'),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) => alias = value,
                  maxLength: 40,
                  decoration: const InputDecoration(labelText: 'Alias locale (es. personale 1)'),
                ),
                const Text('Non inserire email, password, codici o altri segreti.'),
                CheckboxListTile(
                  value: owned,
                  onChanged: (v) => change(() => owned = v ?? false),
                  title: const Text('Confermo di essere il titolare di questo account'),
                ),
                CheckboxListTile(
                  value: impact,
                  onChanged: (v) => change(() => impact = v ?? false),
                  title: const Text('Comprendo le conseguenze; nessuna cancellazione automatica'),
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annulla')),
              FilledButton(
                onPressed: owned && impact ? () {
                  try {
                    Navigator.pop(context, normalizeAccountLabel(alias));
                  } on FormatException {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Alias non valido.')));
                  }
                } : null,
                child: const Text('Aggiungi alla coda'),
              ),
            ],
          );
        });
      },
    );
    if (selected == null || !mounted) return;
    try {
      await widget.repository.prepare(recipe, selected,
          ownershipConfirmed: true, impactAcknowledged: true);
      await _reload();
      _message('Operazione preparata. Nessuna richiesta inviata.');
    } catch (_) {
      _message('Impossibile salvare la richiesta.');
    }
  }

  Future<void> _guide(ErasureRecipe recipe) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apri guida ufficiale'),
        content: Text('Destinazione: ${recipe.guide.host}\nVerifica l’account nel browser. DFC non esegue azioni sul sito.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Apri')),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    try {
      if (!await launchUrl(recipe.guide, mode: LaunchMode.externalApplication)) {
        _message('Browser non disponibile.');
      }
    } catch (_) {
      _message('Browser non disponibile.');
    }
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
                    Text('Coda di cancellazione', style: Theme.of(context).textTheme.headlineSmall),
                    const Text('Modalità assistita: nessun accesso automatico ai siti e nessuna email inviata.'),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      Chip(label: Text('Richieste: ${_jobs.length}')),
                      Chip(label: Text('In corso: ${_jobs.where((j) => !ErasureState.values.byName(j.state).terminal).length}')),
                      Chip(label: Text('Esiti riferiti: ${_jobs.where((j) => [ErasureState.reportedClosed.name, ErasureState.reportedErased.name, ErasureState.partialRetention.name].contains(j.state)).length}')),
                    ]),
                    Wrap(spacing: 8, children: [
                      for (final filter in {'all': 'Tutti', 'open': 'In corso', 'closed': 'Conclusi localmente'}.entries)
                        ChoiceChip(label: Text(filter.value), selected: _filter == filter.key,
                          onSelected: (_) => setState(() => _filter = filter.key)),
                    ]),
                    if (_jobs.isEmpty) const Text('Nessuna operazione. Seleziona un servizio dal catalogo.'),
                    for (final job in _jobs.where((j) => _filter == 'all' ||
                        (_filter == 'closed') == ErasureState.values.byName(j.state).terminal))
                      _jobCard(job),
                    const Divider(height: 32),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.mail_outline),
                      label: const Text('Analizza oggetto di un’email'),
                      onPressed: () async {
                        String subject = '';
                        final signal = await showDialog<EmailSignal>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Indizio email'),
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
                      },
                    ),
                    const Divider(height: 32),
                    Text('Catalogo di procedure ufficiali', style: Theme.of(context).textTheme.titleLarge),
                    const Text('Autorizzazione all’automazione non verificata: solo procedure manuali e assistite.'),
                    TextFormField(
                      initialValue: _query,
                      decoration: const InputDecoration(labelText: 'Cerca servizio o dominio', prefixIcon: Icon(Icons.search)),
                      onChanged: (v) => setState(() => _query = v.toLowerCase()),
                    ),
                    if (!_recipes.any((r) => r.name.toLowerCase().contains(_query.toLowerCase()) ||
                        r.domain.contains(_query.toLowerCase())))
                      const Padding(padding: EdgeInsets.all(12), child: Text('Servizio non ancora verificato. Torna ai risultati e usa Ricerca web per individuare una guida ufficiale. Nessuna procedura viene inventata.')),
                    for (final recipe in _recipes.where((r) =>
                        r.name.toLowerCase().contains(_query.toLowerCase()) ||
                        r.domain.contains(_query.toLowerCase())))
                      Card(
                        margin: const EdgeInsets.only(top: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(recipe.name, style: Theme.of(context).textTheme.titleMedium),
                            Text(recipe.domain),
                            Text(recipe.procedure),
                            if (recipe.highImpact) const Text('Attenzione: alto impatto sui dati.'),
                            if (recipe.policy == 'prohibited') const Text('Automazione non consentita: procedura manuale.'),
                            if (recipe.emailConfirmation) const Text('Conferma tramite email prevista.'),
                            Wrap(spacing: 8, children: [
                              FilledButton(onPressed: () => _prepare(recipe), child: const Text('Prepara eliminazione')),
                              TextButton(onPressed: () => _guide(recipe), child: const Text('Guida ufficiale')),
                            ]),
                          ]),
                        ),
                      ),
                  ],
                ),
    );
  }

  Widget _jobCard(ErasureJob job) {
    final state = ErasureState.values.byName(job.state);
    final matches = _recipes.where((recipe) => recipe.domain == job.domain && recipe.version == job.recipeVersion);
    final recipe = matches.isEmpty ? null : matches.first;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${recipe?.name ?? job.domain} · ${job.accountLabel}', style: Theme.of(context).textTheme.titleMedium),
          Chip(label: Text(state.label)),
          if (job.dueAt != null) Text('Promemoria indicativo: ${job.dueAt!.toLocal().toString().split(' ').first}. Non prova la cancellazione.'),
          if (recipe == null) const Text('Procedura da riesaminare.'),
          if (state == ErasureState.waitingProvider || state == ErasureState.privacyPending)
            const Text('Non riaccedere all’account in attesa: potresti annullare la cancellazione.'),
          Wrap(spacing: 8, children: [
            if (recipe != null && !state.terminal) ...[
              if (state != ErasureState.waitingProvider && state != ErasureState.privacyPending)
                OutlinedButton(onPressed: () => _guide(recipe), child: const Text('Guida ufficiale')),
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
