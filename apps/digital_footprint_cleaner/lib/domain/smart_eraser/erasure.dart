import 'dart:convert';

import 'package:flutter/services.dart';

enum ErasureState {
  prepared,
  awaitingEmail,
  waitingProvider,
  privacyPending,
  reportedClosed,
  reportedErased,
  partialRetention,
  unresolved,
  cancelled,
}

extension ErasureStateLabels on ErasureState {
  String get label => switch (this) {
        ErasureState.prepared => 'Da avviare',
        ErasureState.awaitingEmail => 'Conferma email richiesta',
        ErasureState.waitingProvider => 'Richiesta inoltrata',
        ErasureState.privacyPending => 'Richiesta privacy inoltrata',
        ErasureState.reportedClosed => 'Chiusura riferita dall’utente',
        ErasureState.reportedErased => 'Cancellazione riferita dall’utente',
        ErasureState.partialRetention => 'Dati residui riferiti dall’utente',
        ErasureState.unresolved => 'Esito non verificato',
        ErasureState.cancelled => 'Annullata localmente',
      };

  bool get terminal => [
        ErasureState.reportedClosed,
        ErasureState.reportedErased,
        ErasureState.partialRetention,
        ErasureState.cancelled,
      ].contains(this);
}

bool canTransition(ErasureState from, ErasureState to) {
  if (from == to || from.terminal) return false;
  if (to == ErasureState.cancelled) return true;
  if (from == ErasureState.prepared) {
    return [
      ErasureState.awaitingEmail,
      ErasureState.waitingProvider,
      ErasureState.privacyPending,
      ErasureState.unresolved,
    ].contains(to);
  }
  if (from == ErasureState.awaitingEmail) {
    return [
      ErasureState.waitingProvider,
      ErasureState.privacyPending,
      ErasureState.unresolved,
    ].contains(to);
  }
  return to != ErasureState.prepared && to != ErasureState.awaitingEmail;
}

class ErasureRecipe {
  ErasureRecipe.fromJson(Map<String, dynamic> json)
      : name = json['name'] as String,
        domain = json['domain'] as String,
        guide = Uri.parse(json['guide'] as String),
        action = json['action'] == null ? null : Uri.parse(json['action'] as String),
        procedure = json['procedure'] as String,
        policy = json['policy'] as String,
        highImpact = json['highImpact'] as bool,
        emailConfirmation = json['emailConfirmation'] as bool,
        waitDays = json['waitDays'] as int?,
        version = json['version'] as int,
        privacyContact = json['privacyContact'] as String? {
    if (guide.scheme != 'https' ||
        guide.userInfo.isNotEmpty ||
        guide.host.isEmpty ||
        guide.hasPort ||
        !['unverified', 'prohibited'].contains(policy)) {
      throw const FormatException('Invalid bundled erasure recipe');
    }
    final contact = privacyContact;
    if (contact != null && !RegExp(r'^[a-zA-Z0-9._+-]+@[a-zA-Z0-9.-]+$').hasMatch(contact)) {
      throw const FormatException('Invalid privacy contact');
    }
    if (contact != null && contact.split('@').last.toLowerCase() != domain) {
      throw const FormatException('Privacy contact must belong to the service');
    }
    final target = action;
    if (target != null && (target.scheme != 'https' || target.userInfo.isNotEmpty ||
        target.hasPort || (target.host != domain && !target.host.endsWith('.$domain')))) {
      throw const FormatException('Invalid official action URL');
    }
  }

  // A local placeholder for a discovered service without a vetted procedure.
  // Never launch the empty URI or invent a deletion/support address.
  ErasureRecipe.unlisted(this.domain, this.name)
      : guide = Uri(),
        action = null,
        procedure = 'Individua il canale privacy ufficiale e verifica il titolare del sito.',
        policy = 'unverified',
        highImpact = true,
        emailConfirmation = false,
        waitDays = null,
        version = 0,
        privacyContact = null;

  bool get hasOfficialGuide => version > 0;

  final String name;
  final String domain;
  final Uri guide;
  final Uri? action;
  Uri get startUri => action ?? guide;
  final String procedure;
  final String policy;
  final bool highImpact;
  final bool emailConfirmation;
  final int? waitDays;
  final int version;
  final String? privacyContact;

  // No provider has a validated account-deletion automation permission yet.
  bool get allowsAutomation => false;
}

Future<List<ErasureRecipe>> loadErasureCatalog() async {
  final raw = await rootBundle.loadString('assets/erasure_catalog.json');
  final values = jsonDecode(raw) as List<dynamic>;
  final recipes = values
      .map((item) => ErasureRecipe.fromJson(item as Map<String, dynamic>))
      .toList();
  if (recipes.map((item) => item.domain).toSet().length != recipes.length) {
    throw const FormatException('Duplicate erasure recipe');
  }
  return List.unmodifiable(recipes);
}

String normalizeAccountLabel(String label) {
  final normalized = label.trim().toLowerCase();
  if (!RegExp(r'^[a-z0-9][a-z0-9 _-]{0,39}$').hasMatch(normalized)) {
    throw const FormatException('Usa un alias locale, senza email o password.');
  }
  return normalized;
}

String privacyDraft(ErasureRecipe recipe) =>
    'Oggetto: Richiesta di cancellazione dei dati personali — ${recipe.name}\n\n'
    'Desidero esercitare il diritto di cancellazione ai sensi dell’art. 17 '
    'del Regolamento (UE) 2016/679, se applicabile. Vi chiedo di chiudere '
    'il mio account [identificativo da compilare sul canale ufficiale] e '
    'di cancellare i dati personali associati, indicando eventuali dati '
    'conservati, motivazioni e tempi. Vi chiedo conferma dell’esito.\n\n'
    'Cordiali saluti.';

/// Opens a user-controlled composer, never sends mail. Address is restricted
/// to an officially documented, bundled service contact.
Uri? privacyComposerUri(ErasureRecipe recipe, {String? verifiedEmail}) {
  final contact = recipe.privacyContact;
  if (contact == null || !recipe.hasOfficialGuide) return null;
  final email = verifiedEmail?.trim();
  final identifier = email != null && RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)
      ? 'associato a $email' : 'associato all’indirizzo da cui invio questa richiesta';
  final subject = 'Richiesta di cancellazione account e dati personali';
  final body = 'Buongiorno,\n\nchiedo la chiusura del mio account $identifier e la cancellazione dei dati personali associati ai sensi dell’art. 17 GDPR, se applicabile. Vi chiedo conferma dell’esito ed eventuali informazioni sui dati da conservare.\n\nCordiali saluti.';
  return Uri(scheme: 'mailto', path: contact,
      query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}');
}

enum EmailSignal { unknown, confirmation, cancellationUndo, received, completion }

// A hint only: never a proof, never follows or parses URLs, never stores email.
EmailSignal classifyErasureSubject(String subject) {
  final s = subject.toLowerCase();
  if (RegExp(r'cancel (your |the )?(deletion|request)|reactivat|riattiv|annulla.*(elimin|cancell)|restore account').hasMatch(s)) {
    return EmailSignal.cancellationUndo;
  }
  if (RegExp(r'confirm.*(delet|eras|clos)|conferm.*(elimin|cancell|chius)').hasMatch(s)) {
    return EmailSignal.confirmation;
  }
  if (RegExp(r'(account|data).*(has been|have been|successfully).*(deleted|erased|closed)|account.*(eliminato|cancellato|chiuso)').hasMatch(s)) {
    return EmailSignal.completion;
  }
  if (RegExp(r'(request|richiesta).*(received|submitted|ricevuta|inoltrata)').hasMatch(s)) {
    return EmailSignal.received;
  }
  return EmailSignal.unknown;
}
