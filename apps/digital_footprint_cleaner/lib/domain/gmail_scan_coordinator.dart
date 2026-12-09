import 'account_classifier.dart';
import 'account_finding.dart';
import '../data/account_finding_repository.dart';

/// Live, privacy-minimized progress for an explicit Gmail metadata scan.
class GmailScanProgress {
  const GmailScanProgress({
    required this.scannedMessageCount,
    required this.distinctSenderDomainCount,
    this.estimatedMessageCount,
  });

  final int scannedMessageCount;
  final int? estimatedMessageCount;
  final int distinctSenderDomainCount;
}

typedef GmailScanProgressCallback = void Function(GmailScanProgress progress);

/// Privacy-minimized aggregate returned by a platform Gmail scanner.
/// The platform implementation must not return message bodies, subjects,
/// message IDs, full sender addresses, or OAuth tokens.
class GmailSenderDomainAggregate {
  const GmailSenderDomainAggregate({
    required this.domain,
    required this.messageCount,
    this.latestMessageAt,
  });

  final String domain;
  final int messageCount;
  final DateTime? latestMessageAt;
}

/// A bounded scan result containing aggregates only.
class GmailSenderScanBatch {
  const GmailSenderScanBatch({
    required this.scannedMessageCount,
    required this.senderDomains,
    this.truncated = false,
  });

  final int scannedMessageCount;
  final List<GmailSenderDomainAggregate> senderDomains;
  final bool truncated;
}

/// Platform boundary. Implementations must request Gmail read-only access
/// and return only sender-domain aggregates.
abstract interface class GmailSenderMetadataScanner {
  Future<GmailSenderScanBatch?> scanSenderDomains({
    required String expectedEmail,
    required int maxMessages,
    required int lookbackDays,
    GmailScanProgressCallback? onProgress,
  });
}

class GmailScanResult {
  const GmailScanResult({
    required this.scannedMessageCount,
    required this.matchedFindings,
    required this.newFindingsCount,
    required this.truncated,
  });

  final int scannedMessageCount;
  final List<AccountFinding> matchedFindings;
  final int newFindingsCount;
  final bool truncated;
}

/// Coordinates an explicitly invoked, bounded metadata-only scan.
///
/// Invoke only from an explicit user action, never on startup or in background.
class GmailScanCoordinator {
  GmailScanCoordinator({
    required GmailSenderMetadataScanner scanner,
    required AccountClassifier classifier,
    required AccountFindingRepository repository,
  })  : _scanner = scanner,
        _classifier = classifier,
        _repository = repository;

  static const int maxMessagesPerScan = 500;
  static const int lookbackDays = 365;

  final GmailSenderMetadataScanner _scanner;
  final AccountClassifier _classifier;
  final AccountFindingRepository _repository;

  Future<GmailScanResult?> scan({
    required String verifiedEmail,
    GmailScanProgressCallback? onProgress,
  }) async {
    final email = verifiedEmail.trim();
    if (!_isValidEmailShape(email)) {
      throw ArgumentError.value(
        verifiedEmail,
        'verifiedEmail',
        'A verified mailbox address is required.',
      );
    }

    final batch = await _scanner.scanSenderDomains(
      expectedEmail: email,
      maxMessages: maxMessagesPerScan,
      lookbackDays: lookbackDays,
      onProgress: onProgress,
    );

    if (batch == null) return null;

    if (batch.scannedMessageCount < 0 ||
        batch.scannedMessageCount > maxMessagesPerScan) {
      throw StateError('The Gmail scanner returned an invalid message count.');
    }

    final evidence = <AccountEvidence>[];
    final observedDomains = <String>{};
    var aggregatedMessageCount = 0;
    for (final aggregate in batch.senderDomains) {
      final domain = _normalizeDomain(aggregate.domain);
      if (domain == null ||
          aggregate.messageCount < 1 ||
          aggregate.messageCount > batch.scannedMessageCount) {
        throw StateError('The Gmail scanner returned an invalid domain aggregate.');
      }
      if (!observedDomains.add(domain)) {
        throw StateError('The Gmail scanner returned a duplicate domain aggregate.');
      }
      aggregatedMessageCount += aggregate.messageCount;
      if (aggregatedMessageCount > batch.scannedMessageCount) {
        throw StateError('The Gmail scanner returned inconsistent aggregate counts.');
      }
      evidence.add(
        AccountEvidence(
          type: EvidenceType.senderDomain,
          description:
              'Dominio mittente osservato in ${aggregate.messageCount} messaggi '
              'nell’ultimo anno',
          observedAt: aggregate.latestMessageAt,
          observedValue: domain,
        ),
      );
    }

    final findings = _classifier.classify(evidence);
    final existing = await _repository.getAll();
    final knownDomains = existing
        .map((finding) => finding.primaryDomain.toLowerCase())
        .toSet();
    var inserted = 0;
    for (final finding in findings) {
      if (knownDomains.add(finding.primaryDomain.toLowerCase())) {
        await _repository.add(finding);
        inserted++;
      }
    }

    return GmailScanResult(
      scannedMessageCount: batch.scannedMessageCount,
      matchedFindings: List<AccountFinding>.unmodifiable(findings),
      newFindingsCount: inserted,
      truncated: batch.truncated,
    );
  }

  bool _isValidEmailShape(String email) {
    final at = email.indexOf('@');
    return at > 0 &&
        at == email.lastIndexOf('@') &&
        _normalizeDomain(email.substring(at + 1)) != null &&
        !email.contains(RegExp(r'\s'));
  }

  String? _normalizeDomain(String input) {
    var host = input.trim().toLowerCase();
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
