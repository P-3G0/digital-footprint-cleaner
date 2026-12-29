import 'account_finding.dart';
import 'service_definition.dart';

class AccountClassifier {
  const AccountClassifier({required this.catalog});

  final List<ServiceDefinition> catalog;

  List<AccountFinding> classify(List<AccountEvidence> evidence) {
    final findings = <AccountFinding>[];

    for (final service in catalog) {
      final domainEvidence = evidence.where((item) {
        if (item.type != EvidenceType.senderDomain &&
            item.type != EvidenceType.linkDomain &&
            item.type != EvidenceType.messagePattern) {
          return false;
        }
        if (item.type == EvidenceType.messagePattern &&
            (item.semanticCategory == null || item.semanticCategory == MessageSemanticCategory.legacyUnknown)) {
          return false;
        }
        final domain = _normalizeDomain(item.observedValue);
        if (domain == null) return false;
        return service.domains.any((candidate) {
          final normalizedCandidate = _normalizeDomain(candidate);
          return normalizedCandidate != null &&
              (domain == normalizedCandidate ||
                  domain.endsWith('.$normalizedCandidate'));
        });
      }).toList(growable: false);

      if (domainEvidence.isEmpty) continue;

      final strongSemanticDomains = domainEvidence
          .where((item) =>
              item.type == EvidenceType.messagePattern &&
              item.semanticCategory != MessageSemanticCategory.marketing)
          .map((item) => _normalizeDomain(item.observedValue))
          .whereType<String>()
          .toSet();
      final marketingDomains = domainEvidence
          .where((item) =>
              item.type == EvidenceType.messagePattern &&
              item.semanticCategory == MessageSemanticCategory.marketing)
          .map((item) => _normalizeDomain(item.observedValue))
          .whereType<String>()
          .toSet();

      final matched = domainEvidence.where((item) {
        final domain = _normalizeDomain(item.observedValue);
        if (item.type == EvidenceType.linkDomain &&
            domain != null &&
            marketingDomains.contains(domain) &&
            !strongSemanticDomains.contains(domain)) {
          // A newsletter/footer link is not treated as account evidence.
          return false;
        }
        if (item.type == EvidenceType.messagePattern &&
            item.semanticCategory == MessageSemanticCategory.marketing) {
          // Keep marketing context only when independent sender evidence
          // already identifies the service; it never creates a finding.
          return domainEvidence.any((candidate) =>
              candidate.type == EvidenceType.senderDomain &&
              _normalizeDomain(candidate.observedValue) == domain);
        }
        return item.type == EvidenceType.senderDomain ||
            item.type == EvidenceType.linkDomain ||
            item.type == EvidenceType.messagePattern;
      }).toList(growable: false);

      if (matched.isEmpty) continue;

      // Independent evidence types contribute once each. Lifecycle/security
      // signals are stronger than transactional mail; marketing contributes 0.
      final weights = <double>[];
      if (matched.any((e) => e.type == EvidenceType.senderDomain)) {
        weights.add(0.35);
      }
      if (matched.any((e) => e.type == EvidenceType.linkDomain)) {
        weights.add(0.25);
      }
      if (matched.any((e) =>
          e.type == EvidenceType.messagePattern &&
          (e.semanticCategory == MessageSemanticCategory.accountLifecycle ||
              e.semanticCategory == MessageSemanticCategory.accountSecurity))) {
        weights.add(0.45);
      } else if (matched.any((e) =>
          e.type == EvidenceType.messagePattern &&
          e.semanticCategory == MessageSemanticCategory.transactional)) {
        weights.add(0.15);
      }

      final confidence = (1 -
              weights.fold<double>(
                  1, (remaining, weight) => remaining * (1 - weight)))
          .clamp(0.0, 0.95)
          .toDouble();

      findings.add(AccountFinding(
        serviceName: service.name,
        primaryDomain: service.primaryDomain,
        category: service.category,
        confidence: confidence,
        evidence: List.unmodifiable(matched),
      ));
    }

    findings.sort((a, b) => b.confidence.compareTo(a.confidence));
    return findings;
  }

  String? _normalizeDomain(String? input) {
    if (input == null || input.trim().isEmpty) return null;

    final value = input.trim().toLowerCase();
    String host;

    if (value.startsWith('http://') || value.startsWith('https://')) {
      final uri = Uri.tryParse(value);
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        return null;
      }
      host = uri.host.toLowerCase();
    } else {
      host = value.split(RegExp(r'[/\?#]')).first;

      // Bare domains may include a numeric TCP port, but malformed ports
      // and colon-containing host strings are not treated as domains.
      final colonIndex = host.lastIndexOf(':');
      if (colonIndex >= 0) {
        if (host.indexOf(':') != colonIndex) return null;
        final port = int.tryParse(host.substring(colonIndex + 1));
        if (port == null || port < 1 || port > 65535) return null;
        host = host.substring(0, colonIndex);
      }
    }

    if (host.startsWith('www.')) host = host.substring(4);
    if (host.isEmpty || host.length > 253) return null;

    final labels = host.split('.');
    if (labels.length < 2 ||
        labels.any((label) =>
            label.isEmpty ||
            label.length > 63 ||
            !RegExp(r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$')
                .hasMatch(label))) {
      return null;
    }

    return host;
  }
}
