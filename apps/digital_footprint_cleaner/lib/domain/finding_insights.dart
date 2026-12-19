import 'account_finding.dart';

/// Classification of evidence, never a claim that an account exists.
enum FindingSignal {
  account('Registrazione o accesso'),
  transaction('Ordini o pagamenti'),
  newsletter('Newsletter o promozioni'),
  weak('Indizi deboli'),
  infrastructure('Invio email');

  const FindingSignal(this.label);
  final String label;
}

class FindingInsights {
  FindingInsights(AccountFinding finding)
      : signal = _signal(finding),
        latestObservedAt = _latest(finding.evidence),
        latestAccountSignalAt = _latest(finding.evidence.where(_accountSignal));

  final FindingSignal signal;
  final DateTime? latestObservedAt;
  final DateTime? latestAccountSignalAt;

  static bool _accountSignal(AccountEvidence e) =>
      e.type == EvidenceType.messagePattern &&
      (e.semanticCategory == MessageSemanticCategory.accountLifecycle ||
          e.semanticCategory == MessageSemanticCategory.accountSecurity);

  static DateTime? _latest(Iterable<AccountEvidence> items) {
    DateTime? latest;
    for (final item in items) {
      final time = item.observedAt;
      if (time != null && (latest == null || time.isAfter(latest))) latest = time;
    }
    return latest;
  }

  static FindingSignal _signal(AccountFinding finding) {
    if (finding.category.toLowerCase().contains('infrastruttura')) {
      return FindingSignal.infrastructure;
    }
    final evidence = finding.evidence;
    if (evidence.any(_accountSignal)) return FindingSignal.account;
    if (evidence.any((e) => e.type == EvidenceType.messagePattern &&
        e.semanticCategory == MessageSemanticCategory.transactional)) {
      return FindingSignal.transaction;
    }
    final senders = evidence.where((e) => e.type == EvidenceType.senderDomain)
        .map((e) => e.observedValue?.trim().toLowerCase()).whereType<String>().toSet();
    if (evidence.any((e) => e.type == EvidenceType.messagePattern &&
        e.semanticCategory == MessageSemanticCategory.marketing &&
        senders.contains(e.observedValue?.trim().toLowerCase()))) {
      return FindingSignal.newsletter;
    }
    return FindingSignal.weak;
  }

  String get explanation => switch (signal) {
    FindingSignal.account => 'Una email indica una possibile registrazione o attività di sicurezza. Non prova un accesso effettivo.',
    FindingSignal.transaction => 'Una email indica un acquisto o pagamento; può anche essere stato effettuato senza account.',
    FindingSignal.newsletter => 'Sono state trovate comunicazioni promozionali, non una prova di account.',
    FindingSignal.weak => 'Una visita, un link o un mittente non dimostrano una registrazione.',
    FindingSignal.infrastructure => 'Può aver inviato email per altri servizi; non è necessariamente un tuo account.',
  };
}
