import 'account_finding.dart';
import 'initial_service_catalog.dart';
import 'service_definition.dart';

/// Explicitly recognized service aliases, never inferred from similar names or
/// a guessed public suffix. Grouping a service does not verify account ownership.
ServiceDefinition? catalogServiceFor(String domain) {
  final host = domain.trim().toLowerCase();
  for (final service in initialServiceCatalog) {
    if (service.domains.any((alias) =>
        host == alias || host.endsWith('.$alias'))) {
      return service;
    }
  }
  return null;
}

String serviceGroupKey(String domain) =>
    catalogServiceFor(domain)?.primaryDomain ?? domain.trim().toLowerCase();

/// DFC uses Google identity to access the source mailbox. Protect all known
/// Google identity/mail domains even if a stale database contains a deletion job.
bool isProtectedAccountDomain(String domain) {
  final host = domain.trim().toLowerCase().replaceFirst(RegExp(r'\.$'), '');
  const protected = ['google.com', 'google.it', 'gmail.com', 'googlemail.com'];
  return protected.any((root) => host == root || host.endsWith('.$root'));
}

bool hasAccountLifecycleEvidence(AccountFinding finding) => finding.evidence.any(
    (item) => item.type == EvidenceType.messagePattern &&
        (item.semanticCategory == MessageSemanticCategory.accountLifecycle ||
            item.semanticCategory == MessageSemanticCategory.accountSecurity));

/// A repeated, identical subdomain label is an anomaly seen in spam-style
/// sender addresses. It is not proof of maliciousness; keep the evidence,
/// but require a vetted catalog mapping before offering a deletion action.
bool hasAnomalousRepeatedHost(String domain) {
  if (catalogServiceFor(domain) != null) return false;
  final parts = domain.trim().toLowerCase().split('.');
  for (var i = 0; i + 2 < parts.length - 1; i++) {
    if (parts[i].isNotEmpty && parts[i] == parts[i + 1] &&
        parts[i] == parts[i + 2]) return true;
  }
  return false;
}

/// A strong signal is a reason to review, not proof of account ownership.
bool isProbableAccount(AccountFinding finding) =>
    finding.status != FindingStatus.dismissed &&
    finding.status != FindingStatus.notMine &&
    !isProtectedAccountDomain(finding.primaryDomain) &&
    !hasAnomalousRepeatedHost(finding.primaryDomain) &&
    (finding.status == FindingStatus.confirmed ||
        finding.status == FindingStatus.kept ||
        finding.status == FindingStatus.eraseRequested ||
        (!finding.category.startsWith('Infrastruttura email') &&
            hasAccountLifecycleEvidence(finding)));

bool isWeakEvidence(AccountFinding finding) =>
    !isProtectedAccountDomain(finding.primaryDomain) &&
    !isProbableAccount(finding);

/// An explicit intention is mandatory even if registration evidence is strong.
bool canQueueFinding(AccountFinding finding) =>
    finding.status == FindingStatus.eraseRequested &&
    !isProtectedAccountDomain(finding.primaryDomain) &&
    !hasAnomalousRepeatedHost(finding.primaryDomain);

enum ServiceDecision { review, keep, erase, notMine, protected }

extension ServiceDecisionLabel on ServiceDecision {
  String get label => switch (this) {
    ServiceDecision.review => 'Da decidere',
    ServiceDecision.keep => 'Da mantenere',
    ServiceDecision.erase => 'Da eliminare',
    ServiceDecision.notMine => 'Non mio',
    ServiceDecision.protected => 'Protetto',
  };
}

/// Old "confirmed" means recognized, not "keep" or "delete". Old exclusions
/// remain visible as not mine only if every historical match was excluded.
/// A new explicit group decision survives incoming unreviewed scan aliases.
/// Conflicting explicit decisions fail closed and need review.
ServiceDecision serviceDecisionForStatuses(String domain, Iterable<FindingStatus> statuses) {
  if (isProtectedAccountDomain(domain)) return ServiceDecision.protected;
  final values = statuses.toList();
  final explicit = values.where((s) => s == FindingStatus.kept ||
      s == FindingStatus.eraseRequested || s == FindingStatus.notMine).toSet();
  if (explicit.length > 1) return ServiceDecision.review;
  if (explicit.length == 1) {
    return switch (explicit.single) {
      FindingStatus.kept => ServiceDecision.keep,
      FindingStatus.notMine => ServiceDecision.notMine,
      FindingStatus.eraseRequested => hasAnomalousRepeatedHost(domain)
          ? ServiceDecision.review : ServiceDecision.erase,
      _ => ServiceDecision.review,
    };
  }
  if (values.isNotEmpty && values.every((s) => s == FindingStatus.dismissed)) {
    return ServiceDecision.notMine;
  }
  return ServiceDecision.review;
}

class ServiceAccountGroup {
  ServiceAccountGroup(this.domain, Iterable<AccountFinding> findings)
      : findings = List.unmodifiable(findings);
  final String domain;
  final List<AccountFinding> findings;
  ServiceDecision get decision =>
      serviceDecisionForStatuses(domain, findings.map((f) => f.status));
  bool get canErase => decision == ServiceDecision.erase &&
      !isProtectedAccountDomain(domain) && !hasAnomalousRepeatedHost(domain);
  bool get recognizedBefore => findings.any((f) => f.status == FindingStatus.confirmed);
  bool get hasLegacyReview => findings.any((f) => f.status == FindingStatus.legacyReview);
  bool get probable => findings.any(isProbableAccount);
  bool get known => catalogServiceFor(domain) != null;
  bool get anomalous => hasAnomalousRepeatedHost(domain);
  AccountFinding get representative {
    final ordered = [...findings]..sort((a, b) {
      final explicit = (b.status == FindingStatus.eraseRequested ? 1 : 0)
          .compareTo(a.status == FindingStatus.eraseRequested ? 1 : 0);
      if (explicit != 0) return explicit;
      final canonical = (b.primaryDomain.toLowerCase() == domain ? 1 : 0)
          .compareTo(a.primaryDomain.toLowerCase() == domain ? 1 : 0);
      if (canonical != 0) return canonical;
      final confidence = b.confidence.compareTo(a.confidence);
      return confidence != 0 ? confidence : (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return ordered.first;
  }
  String get name => catalogServiceFor(domain)?.name ?? representative.serviceName;
}

List<ServiceAccountGroup> groupAccountFindings(Iterable<AccountFinding> findings) {
  final groups = <String, List<AccountFinding>>{};
  for (final finding in findings) {
    groups.putIfAbsent(serviceGroupKey(finding.primaryDomain), () => []).add(finding);
  }
  return groups.entries.map((entry) => ServiceAccountGroup(entry.key, entry.value)).toList();
}

void validateServiceDecision(String domain, FindingStatus status) {
  if (![FindingStatus.kept, FindingStatus.eraseRequested, FindingStatus.notMine,
        FindingStatus.needsReview].contains(status)) {
    throw StateError('Decisione del servizio non valida.');
  }
  if (isProtectedAccountDomain(domain)) {
    throw StateError('Account protetto.');
  }
  if (status == FindingStatus.eraseRequested && hasAnomalousRepeatedHost(domain)) {
    throw StateError('Dominio anomalo: eliminazione bloccata.');
  }
}

/// A known service with only weak evidence stays reviewable; unfamiliar
/// sender/link-only domains are separated from the main list.
bool belongsInMainList(AccountFinding finding) =>
    isProtectedAccountDomain(finding.primaryDomain) ||
    isProbableAccount(finding) ||
    catalogServiceFor(finding.primaryDomain) != null;
