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
    !isProtectedAccountDomain(finding.primaryDomain) &&
    !hasAnomalousRepeatedHost(finding.primaryDomain) &&
    (finding.status == FindingStatus.confirmed ||
        (!finding.category.startsWith('Infrastruttura email') &&
            hasAccountLifecycleEvidence(finding)));

bool isWeakEvidence(AccountFinding finding) =>
    !isProtectedAccountDomain(finding.primaryDomain) &&
    !isProbableAccount(finding);

bool canQueueFinding(AccountFinding finding) =>
    finding.status != FindingStatus.legacyReview &&
    isProbableAccount(finding);

/// A known service with only weak evidence stays reviewable; unfamiliar
/// sender/link-only domains are separated from the main list.
bool belongsInMainList(AccountFinding finding) =>
    isProtectedAccountDomain(finding.primaryDomain) ||
    isProbableAccount(finding) ||
    catalogServiceFor(finding.primaryDomain) != null;
