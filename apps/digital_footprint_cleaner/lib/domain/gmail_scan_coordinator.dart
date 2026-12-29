import 'account_classifier.dart';
import 'account_finding.dart';
import 'account_quality.dart';
import '../data/account_finding_repository.dart';

/// Live, privacy-minimized progress for an explicit Gmail content scan.
enum GmailScanPhase { reading, classifying, saving }

class GmailScanProgress {
  const GmailScanProgress({
    required this.scannedMessageCount,
    required this.distinctDomainCount,
    this.estimatedMessageCount,
    this.phase = GmailScanPhase.reading,
    this.checkpoint,
    this.savedFindingCount,
    this.checkpointSaved = false,
  });

  final int scannedMessageCount;
  final int? estimatedMessageCount;
  final int distinctDomainCount;
  final GmailScanPhase phase;
  final GmailSenderScanBatch? checkpoint;
  final int? savedFindingCount;
  final bool checkpointSaved;
}

typedef GmailScanProgressCallback = void Function(GmailScanProgress progress);

/// Privacy-minimized aggregate returned by a platform Gmail scanner.
/// Message bodies, subjects, message IDs, full sender addresses and OAuth tokens
/// must remain on the device and never cross this platform boundary.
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

/// Domains extracted from message links locally on Android.
class GmailLinkDomainAggregate {
  const GmailLinkDomainAggregate({
    required this.domain,
    required this.messageCount,
    this.latestMessageAt,
  });

  final String domain;
  final int messageCount;
  final DateTime? latestMessageAt;
}

/// A bounded, privacy-minimized semantic signal associated with a domain.
class GmailSemanticSignalAggregate {
  const GmailSemanticSignalAggregate({
    required this.domain,
    required this.category,
    required this.messageCount,
    this.latestMessageAt,
  });

  final String domain;
  final MessageSemanticCategory category;
  final int messageCount;
  final DateTime? latestMessageAt;
}

/// A bounded scan result containing aggregates only.
class GmailSenderScanBatch {
  const GmailSenderScanBatch({
    required this.scannedMessageCount,
    required this.senderDomains,
    this.linkDomains = const [],
    this.semanticSignals = const [],
    this.truncated = false,
    this.interrupted = false,
  });

  final int scannedMessageCount;
  final List<GmailSenderDomainAggregate> senderDomains;
  final List<GmailLinkDomainAggregate> linkDomains;
  final List<GmailSemanticSignalAggregate> semanticSignals;
  final bool truncated;
  final bool interrupted;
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
    this.interrupted = false,
  });

  final int scannedMessageCount;

  /// Includes catalog matches and explicitly labelled unclassified domains.
  /// A sender-domain observation alone is never proof of account ownership.
  final List<AccountFinding> matchedFindings;
  final int newFindingsCount;
  final bool truncated;
  final bool interrupted;

  int get probableAccountCount => matchedFindings.where(isProbableAccount).map((f) => serviceGroupKey(f.primaryDomain)).toSet().length;

  int get weakEvidenceCount => matchedFindings.where(isWeakEvidence).map((f) => serviceGroupKey(f.primaryDomain)).toSet().length;

  int get recognizedServiceCount => matchedFindings
      .where((finding) =>
          !finding.category.contains('da verificare') &&
          !finding.category.startsWith('Infrastruttura email'))
      .length;

  int get unclassifiedDomainCount => matchedFindings
      .where((finding) =>
          finding.category.startsWith('Dominio/servizio') ||
          finding.category.startsWith('Infrastruttura email'))
      .length;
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

  // These domains are common email delivery/marketing infrastructure. They
  // remain visible for review, but are never labelled as a discovered account.
  static const Set<String> _mailInfrastructureDomains = {
    'sendgrid.net',
    'sendgrid.com',
    'mailchimp.com',
    'list-manage.com',
    'amazonses.com',
    'mailgun.org',
    'mailgun.com',
    'mandrillapp.com',
    'sparkpostmail.com',
    'sparkpost.com',
    'constantcontact.com',
    'hubspotemail.net',
    'postmarkapp.com',
    'klaviyomail.com',
    'getresponse.com',
  };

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

    var pending = Future<void>.value();
    var savedNew = 0;
    int? savedCount;
    GmailScanProgress? latest;
    int lastCheckpoint = 0;
    GmailSenderScanBatch? batch;
    try {
      batch = await _scanner.scanSenderDomains(
        expectedEmail: email,
        maxMessages: maxMessagesPerScan,
        lookbackDays: lookbackDays,
        onProgress: (progress) {
          latest = progress;
          onProgress?.call(GmailScanProgress(
            scannedMessageCount: progress.scannedMessageCount,
            distinctDomainCount: progress.distinctDomainCount,
            estimatedMessageCount: progress.estimatedMessageCount,
            savedFindingCount: savedCount,
          ));
          final checkpoint = progress.checkpoint;
          if (checkpoint == null || checkpoint.scannedMessageCount <= lastCheckpoint) return;
          lastCheckpoint = checkpoint.scannedMessageCount;
          pending = pending.then((_) async {
            GmailScanResult result;
            try {
              result = await _processBatch(checkpoint);
            } catch (_) {
              // The final cumulative result retries any failed checkpoint.
              return;
            }
            savedNew += result.newFindingsCount;
            savedCount = result.matchedFindings.length;
            final current = latest!;
            onProgress?.call(GmailScanProgress(
              scannedMessageCount: current.scannedMessageCount,
              distinctDomainCount: current.distinctDomainCount,
              estimatedMessageCount: current.estimatedMessageCount,
              savedFindingCount: savedCount,
              checkpointSaved: true,
            ));
          });
        },
      );
    } catch (_) {
      await pending;
      rethrow;
    }
    await pending;
    if (batch == null) return null;
    final result = await _processBatch(batch, onProgress: onProgress);
    return GmailScanResult(
      scannedMessageCount: result.scannedMessageCount,
      matchedFindings: result.matchedFindings,
      newFindingsCount: savedNew + result.newFindingsCount,
      truncated: result.truncated,
      interrupted: result.interrupted,
    );
  }

  Future<GmailScanResult> _processBatch(
    GmailSenderScanBatch batch, {GmailScanProgressCallback? onProgress}
  ) async {
    if (batch.scannedMessageCount < 0 ||
        batch.scannedMessageCount > maxMessagesPerScan) {
      throw StateError('The Gmail scanner returned an invalid message count.');
    }

    final domainCount = {...batch.senderDomains.map((a) => a.domain), ...batch.linkDomains.map((a) => a.domain)}.length;
    onProgress?.call(GmailScanProgress(scannedMessageCount: batch.scannedMessageCount,
      distinctDomainCount: domainCount, phase: GmailScanPhase.classifying));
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
              'nell’ultimo anno; non costituisce prova di registrazione',
          observedAt: aggregate.latestMessageAt,
          observedValue: domain,
        ),
      );
    }

    final observedLinkDomains = <String>{};
    for (final aggregate in batch.linkDomains) {
      final domain = _normalizeDomain(aggregate.domain);
      if (domain == null ||
          aggregate.messageCount < 1 ||
          aggregate.messageCount > batch.scannedMessageCount) {
        throw StateError('The Gmail scanner returned an invalid link aggregate.');
      }
      if (!observedLinkDomains.add(domain)) {
        throw StateError('The Gmail scanner returned a duplicate link aggregate.');
      }
      evidence.add(
        AccountEvidence(
          type: EvidenceType.linkDomain,
          description:
              'Dominio estratto dai link di ${aggregate.messageCount} messaggi; '
              'non costituisce prova di registrazione',
          observedAt: aggregate.latestMessageAt,
          observedValue: domain,
        ),
      );
    }

    final semanticKeys = <String>{};
    for (final aggregate in batch.semanticSignals) {
      final domain = _normalizeDomain(aggregate.domain);
      if (domain == null ||
          aggregate.messageCount < 1 ||
          aggregate.messageCount > batch.scannedMessageCount) {
        throw StateError('The Gmail scanner returned invalid semantic evidence.');
      }
      final key = domain + ':' + aggregate.category.name;
      if (!semanticKeys.add(key)) {
        throw StateError('The Gmail scanner returned duplicate semantic evidence.');
      }
      final count = aggregate.messageCount.toString();
      evidence.add(
        AccountEvidence(
          type: EvidenceType.messagePattern,
          description: switch (aggregate.category) {
            MessageSemanticCategory.accountLifecycle =>
              'Messaggio con segnale di registrazione/verifica account osservato in ' + count + ' comunicazioni',
            MessageSemanticCategory.accountSecurity =>
              'Messaggio con segnale di sicurezza/accesso account osservato in ' + count + ' comunicazioni',
            MessageSemanticCategory.transactional =>
              'Messaggio transazionale (ordine, pagamento o fattura) osservato in ' + count + ' comunicazioni',
            MessageSemanticCategory.marketing =>
              'Messaggio promozionale/newsletter osservato in ' + count + ' comunicazioni; non prova un account',
            MessageSemanticCategory.legacyUnknown => 'Evidenza storica non classificata; non prova un account',
          },
          observedAt: aggregate.latestMessageAt,
          observedValue: domain,
          semanticCategory: aggregate.category,
        ),
      );
    }

    final findings = _classifier.classify(evidence);
    final classifiedEvidenceValues = findings
        .expand((finding) => finding.evidence)
        .map((item) => _normalizeDomain(item.observedValue ?? ''))
        .whereType<String>()
        .toSet();

    // Preserve every syntactically valid sender domain that the catalog does
    // not recognize. Keep mail vendors separate from possible service domains.
    final unclassifiedEvidence = <String, List<AccountEvidence>>{};
    for (final item in evidence) {
      final domain = _normalizeDomain(item.observedValue ?? '');
      if (domain == null || classifiedEvidenceValues.contains(domain)) continue;
      unclassifiedEvidence.putIfAbsent(domain, () => []).add(item);
    }
    for (final entry in unclassifiedEvidence.entries) {
      final domain = entry.key;
      final domainEvidence = entry.value;
      final hasSenderEvidence = domainEvidence.any(
        (item) => item.type == EvidenceType.senderDomain,
      );
      final hasNonMarketingSemantic = evidence.any(
        (item) =>
            item.type == EvidenceType.messagePattern &&
            item.observedValue == domain &&
            item.semanticCategory != MessageSemanticCategory.marketing &&
            item.semanticCategory != MessageSemanticCategory.legacyUnknown,
      );
      final hasMarketingSemantic = evidence.any(
        (item) =>
            item.type == EvidenceType.messagePattern &&
            item.observedValue == domain &&
            item.semanticCategory == MessageSemanticCategory.marketing,
      );
      // A newsletter's link hosts are not promoted to possible accounts unless
      // the same domain also appears as a sender or has a stronger signal.
      if (!hasSenderEvidence &&
          hasMarketingSemantic &&
          !hasNonMarketingSemantic) {
        continue;
      }
      final isInfrastructure = _isMailInfrastructureDomain(domain);
      final hasLifecycle = domainEvidence.any((item) =>
          item.type == EvidenceType.messagePattern &&
          (item.semanticCategory == MessageSemanticCategory.accountLifecycle ||
              item.semanticCategory == MessageSemanticCategory.accountSecurity));
      findings.add(
        AccountFinding(
          serviceName: domain,
          primaryDomain: domain,
          category: isInfrastructure
              ? 'Infrastruttura email - da verificare'
              : 'Dominio/servizio - da verificare',
          confidence: isInfrastructure ? 0.05 : hasLifecycle ? 0.60 : 0.15,
          evidence: entry.value,
        ),
      );
    }

    onProgress?.call(GmailScanProgress(scannedMessageCount: batch.scannedMessageCount,
      distinctDomainCount: domainCount, phase: GmailScanPhase.saving));
    var inserted = 0;
    final repository = _repository;
    if (repository is DriftAccountFindingRepository) {
      inserted = await repository.saveScanFindings(findings);
    } else {
      final existing = await _repository.getAll();
      final existingByDomain = {
        for (final finding in existing) finding.primaryDomain.toLowerCase(): finding,
      };
      for (final finding in findings) {
        final key = finding.primaryDomain.toLowerCase();
        final stored = existingByDomain[key];
        if (stored == null) {
          await _repository.add(finding);
          inserted++;
        } else {
          // A later scan can reveal a different evidence type for the same
          // service. Merge it locally instead of silently discarding it.
          await _repository.mergeEvidence(
            stored,
            evidence: finding.evidence,
            confidence: finding.confidence,
          );
        }
      }
  
      }

    final refreshed = await _repository.getAll();
    final refreshedByDomain = {
      for (final finding in refreshed) finding.primaryDomain.toLowerCase(): finding,
    };
    final resultFindings = findings
        .map((finding) => refreshedByDomain[finding.primaryDomain.toLowerCase()] ?? finding)
        .toList(growable: false);

    return GmailScanResult(
      scannedMessageCount: batch.scannedMessageCount,
      matchedFindings: List<AccountFinding>.unmodifiable(resultFindings),
      newFindingsCount: inserted,
      truncated: batch.truncated,
      interrupted: batch.interrupted,
    );
  }

  bool _isMailInfrastructureDomain(String domain) {
    return _mailInfrastructureDomains.any(
      (candidate) => domain == candidate || domain.endsWith('.$candidate'),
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
    while (host.startsWith('www.')) host = host.substring(4);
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
