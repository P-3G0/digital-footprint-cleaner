enum FindingStatus {
  needsReview,
  confirmed,
  dismissed,
  deletionConfirmed,
  kept,
  removalPending;

  /// Legacy confirmed records meant 'recognized', not 'keep'. They still
  /// require an explicit keep/remove decision after upgrading.
  bool get requiresDecision => this == FindingStatus.needsReview || this == FindingStatus.confirmed;
}

enum EvidenceType {
  senderDomain,
  linkDomain,
  messagePattern,
  manual,
  browserHistory,
  publicWeb,
}

enum MessageSemanticCategory {
  accountLifecycle,
  accountSecurity,
  transactional,
  marketing,
}

class AccountEvidence {
  const AccountEvidence({
    required this.type,
    required this.description,
    this.observedAt,
    this.observedValue,
    this.semanticCategory,
  });

  final EvidenceType type;
  final String description;
  final DateTime? observedAt;
  final String? observedValue;
  final MessageSemanticCategory? semanticCategory;
}

class AccountFinding {
  AccountFinding({
    this.id,
    required this.serviceName,
    required this.primaryDomain,
    required this.category,
    required this.confidence,
    required List<AccountEvidence> evidence,
    this.status = FindingStatus.needsReview,
  }) : evidence = List<AccountEvidence>.unmodifiable(evidence) {
    if (id != null && id! <= 0) {
      throw ArgumentError.value(id, 'id', 'Must be a positive persisted ID');
    }
    if (!confidence.isFinite || confidence < 0 || confidence > 1) {
      throw ArgumentError.value(
        confidence,
        'confidence',
        'Must be a finite number between 0 and 1',
      );
    }
  }

  /// Stable local identity assigned by a repository after insertion.
  final int? id;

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
      id: this.id,
      serviceName: serviceName ?? this.serviceName,
      primaryDomain: primaryDomain ?? this.primaryDomain,
      category: category ?? this.category,
      confidence: confidence ?? this.confidence,
      evidence: evidence ?? this.evidence,
      status: status ?? this.status,
    );
  }
}
