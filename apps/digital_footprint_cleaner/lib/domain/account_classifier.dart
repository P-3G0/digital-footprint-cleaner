import 'account_finding.dart';
import 'service_definition.dart';

class AccountClassifier {
  const AccountClassifier({required this.catalog});

  final List<ServiceDefinition> catalog;

  List<AccountFinding> classify(List<AccountEvidence> evidence) {
    final findings = <AccountFinding>[];

    for (final service in catalog) {
      final matched = evidence.where((item) {
        if (item.type != EvidenceType.senderDomain &&
            item.type != EvidenceType.linkDomain) {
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
      }).toList();

      if (matched.isEmpty) continue;

      // Independent evidence types increase confidence without allowing
      // repeated copies of the same signal to inflate the score.
      final weights = <double>[];
      if (matched.any((e) => e.type == EvidenceType.senderDomain)) {
        weights.add(0.75);
      }
      if (matched.any((e) => e.type == EvidenceType.linkDomain)) {
        weights.add(0.65);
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
    var value = input.trim().toLowerCase();
    value = value.replaceFirst(RegExp(r'^https?://'), '');
    value = value.split('/').first;
    value = value.split(':').first;
    if (value.startsWith('www.')) value = value.substring(4);
    if (!RegExp(r'^[a-z0-9.-]+$').hasMatch(value) ||
        value.startsWith('.') ||
        value.endsWith('.') ||
        value.contains('..')) {
      return null;
    }
    return value;
  }
}
