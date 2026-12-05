enum FindingStatus {
  needsReview,
  confirmed,
  dismissed,
}

enum EvidenceType {
  senderDomain,
  linkDomain,
  messagePattern,
  manual,
}

class AccountEvidence {
  const AccountEvidence({
    required this.type,
    required this.description,
    this.observedAt,
    this.observedValue,
  });

  final EvidenceType type;
  final String description;
  final DateTime? observedAt;
  final String? observedValue;
}

class AccountFinding {
  AccountFinding({
    required this.serviceName,
    required this.primaryDomain,
    required this.category,
    required this.confidence,
    required List<AccountEvidence> evidence,
    this.status = FindingStatus.needsReview,
  }) : evidence = List<AccountEvidence>.unmodifiable(evidence) {
    if (!confidence.isFinite || confidence < 0 || confidence > 1) {
      throw ArgumentError.value(
        confidence,
        'confidence',
        'Must be a finite number between 0 and 1',
      );
    }
  }

  final String serviceName;
  final String primaryDomain;
  final String category;
  final double confidence;
  final List<AccountEvidence> evidence;
  final FindingStatus status;

  AccountFinding copyWith({
    String? serviceName,
    String? primaryDomain,
    String? category,
    double? confidence,
    List<AccountEvidence>? evidence,
    FindingStatus? status,
  }) {
    return AccountFinding(
      serviceName: serviceName ?? this.serviceName,
      primaryDomain: primaryDomain ?? this.primaryDomain,
      category: category ?? this.category,
      confidence: confidence ?? this.confidence,
      evidence: evidence ?? this.evidence,
      status: status ?? this.status,
    );
  }
}
