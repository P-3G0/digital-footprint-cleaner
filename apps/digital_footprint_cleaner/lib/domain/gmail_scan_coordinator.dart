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
    this.lotNumber,
  });

  final int scannedMessageCount;
  final int? estimatedMessageCount;
  final int distinctDomainCount;
  final GmailScanPhase phase;
  final GmailSenderScanBatch? checkpoint;
  final int? savedFindingCount;
  final bool checkpointSaved;
  /// The current lot of a continuous run; null for an individual lot.
  final int? lotNumber;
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
    this.nextPageToken,
    this.pageBoundary = false,
  });

  final String? nextPageToken;
  final bool pageBoundary;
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

/// Optional platform capability: continue a fixed mailbox snapshot in bounded lots.
abstract interface class ResumableGmailScanner implements GmailSenderMetadataScanner {
  @override
  Future<GmailSenderScanBatch?> scanSenderDomains({
    required String expectedEmail,
    required int maxMessages,
    required int lookbackDays,
    GmailScanProgressCallback? onProgress,
    int? beforeEpochSeconds,
    String? resumePageToken,
  });
}

class GmailScanPosition {
  const GmailScanPosition({required this.beforeEpochSeconds, required this.processed,
    this.nextPageToken});
  final int beforeEpochSeconds;
  final int processed;
  final String? nextPageToken;
}

abstract interface class GmailScanPositionStore {
  Future<GmailScanPosition?> read(String verifiedEmail);
  Future<void> write(String verifiedEmail, GmailScanPosition position);
  Future<void> clear(String verifiedEmail);
}

/// One explicitly started run. Pause is cooperative, not a forced cancellation
/// of database writes or an in-flight Gmail request.
class GmailScanRunControl {
  bool _pauseRequested = false;
  bool get pauseRequested => _pauseRequested;
  void requestPause() => _pauseRequested = true;
}

class GmailScanResult {
  const GmailScanResult({
    required this.scannedMessageCount,
    required this.matchedFindings,
    required this.newFindingsCount,
    required this.truncated,
    this.interrupted = false,
    this.paused = false,
    this.authorizationCancelled = false,
    this.completedLots = 1,
  });

  final bool paused;
  final bool authorizationCancelled;
  final int completedLots;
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
    GmailScanPositionStore? positionStore,
  })  : _scanner = scanner,
        _classifier = classifier,
        _repository = repository,
        _positionStore = positionStore;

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
  final GmailScanPositionStore? _positionStore;

  Future<void> resetPosition(String verifiedEmail) async {
    await _positionStore?.clear(verifiedEmail.trim());
  }

  /// Continue bounded native lots until the fixed mailbox snapshot is complete,
  /// the user requests a pause, authorization is cancelled or a failure occurs.
  /// Only a persisted continuation may start another lot. No parallel Gmail
  /// requests are added and the native quota/backoff policy remains unchanged.
  Future<GmailScanResult?> scanAll({
    required String verifiedEmail,
    required GmailScanRunControl control,
    GmailScanProgressCallback? onProgress,
    Duration interLotDelay = const Duration(seconds: 1),
  }) async {
    final email = verifiedEmail.trim();
    final store = _positionStore;
    if (_scanner is! ResumableGmailScanner || store == null) {
      if (control.pauseRequested) return null;
      return scan(verifiedEmail: email, onProgress: onProgress);
    }
    if (!_isValidEmailShape(email)) throw ArgumentError('A verified mailbox is required.');
    GmailScanResult? last;
    var lots = 0;
    var added = 0;
    final seenCursors = <String>{};
    final initial = await store.read(email);
    if (initial?.nextPageToken != null) seenCursors.add(initial!.nextPageToken!);
    var previousCount = initial?.processed ?? 0;

    GmailScanResult summary(GmailScanResult result, {bool paused = false,
        bool cancelled = false}) => GmailScanResult(
      scannedMessageCount: result.scannedMessageCount,
      matchedFindings: result.matchedFindings,
      newFindingsCount: added,
      truncated: result.truncated,
      interrupted: result.interrupted,
      paused: paused,
      authorizationCancelled: cancelled,
      completedLots: lots,
    );

    while (!control.pauseRequested) {
      final result = await scan(
        verifiedEmail: email,
        onProgress: (progress) => onProgress?.call(GmailScanProgress(
          scannedMessageCount: progress.scannedMessageCount,
          // The native estimate only covers one bounded lot, not the mailbox.
          estimatedMessageCount: null,
          distinctDomainCount: progress.distinctDomainCount,
          phase: progress.phase,
          checkpointSaved: progress.checkpointSaved,
          savedFindingCount: progress.savedFindingCount,
          lotNumber: lots + 1,
        )),
      );
      if (result == null) {
        return last == null ? null : summary(last, cancelled: true);
      }
      last = result;
      lots++;
      added += result.newFindingsCount;
      if (result.interrupted || !result.truncated) return summary(result);
      if (control.pauseRequested) return summary(result, paused: true);
      final next = await store.read(email);
      final token = next?.nextPageToken;
      if (next == null || token == null || next.processed != result.scannedMessageCount ||
          next.processed <= previousCount || !seenCursors.add(token)) {
        // Do not spin forever, restart the snapshot, or skip a failed checkpoint.
        // The user can retry after inspecting the saved results.
        throw StateError('The Gmail continuation did not advance safely.');
      }
      previousCount = next.processed;
      if (interLotDelay > Duration.zero) await Future<void>.delayed(interLotDelay);
    }
    return last == null ? null : summary(last, paused: true);
  }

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

    final scanner = _scanner;
    final positionStore = _positionStore;
    final position = scanner is ResumableGmailScanner && positionStore != null
        ? (await positionStore.read(email) ??
            GmailScanPosition(beforeEpochSeconds: DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000 + 1,
                processed: 0))
        : null;
    final baseCount = position?.processed ?? 0;
    void report(GmailScanProgress progress) {
      onProgress?.call(GmailScanProgress(
        scannedMessageCount: baseCount + progress.scannedMessageCount,
        estimatedMessageCount: progress.estimatedMessageCount == null ? null :
            baseCount + progress.estimatedMessageCount!,
        distinctDomainCount: progress.distinctDomainCount,
        phase: progress.phase,
        checkpoint: progress.checkpoint,
        savedFindingCount: progress.savedFindingCount,
        checkpointSaved: progress.checkpointSaved,
      ));
    }

    Future<void> savePosition(GmailSenderScanBatch result, {bool finalResult = false}) async {
      if (position == null || positionStore == null || result.interrupted || !result.pageBoundary) return;
      if (result.truncated) {
        final next = result.nextPageToken;
        if (next == null || next.isEmpty || next == position.nextPageToken) {
          throw StateError('The Gmail scanner returned an invalid continuation.');
        }
        // Persist only after the corresponding findings commit. If writing the
        // cursor fails, repeating a page is safe; skipping an unsaved page is not.
        await positionStore.write(email, GmailScanPosition(
          beforeEpochSeconds: position.beforeEpochSeconds,
          processed: baseCount + result.scannedMessageCount,
          nextPageToken: next,
        ));
      } else if (finalResult) {
        await positionStore.clear(email);
      }
    }

    var pending = Future<void>.value();
    var savedNew = 0;
    int? savedCount;
    GmailScanProgress? latest;
    int lastCheckpoint = 0;
    GmailSenderScanBatch? batch;
    void handleProgress(GmailScanProgress progress) {
          latest = progress;
          report(GmailScanProgress(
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
              savedNew += result.newFindingsCount;
              await savePosition(checkpoint);
            } catch (_) {
              // The final cumulative result retries any failed checkpoint.
              return;
            }
            savedCount = result.matchedFindings.length;
            final current = latest!;
            report(GmailScanProgress(
              scannedMessageCount: current.scannedMessageCount,
              distinctDomainCount: current.distinctDomainCount,
              estimatedMessageCount: current.estimatedMessageCount,
              savedFindingCount: savedCount,
              checkpointSaved: true,
            ));
          });
        }
    try {
      batch = position != null && scanner is ResumableGmailScanner
          ? await scanner.scanSenderDomains(expectedEmail: email,
              maxMessages: maxMessagesPerScan, lookbackDays: lookbackDays,
              beforeEpochSeconds: position.beforeEpochSeconds,
              resumePageToken: position.nextPageToken, onProgress: handleProgress)
          : await scanner.scanSenderDomains(expectedEmail: email,
              maxMessages: maxMessagesPerScan, lookbackDays: lookbackDays,
              onProgress: handleProgress);
    } catch (_) {
      await pending;
      rethrow;
    }
    await pending;
    if (batch == null) return null;
    if (position != null && !batch.interrupted && !batch.pageBoundary) {
      throw StateError('The Gmail scanner returned an incomplete page boundary.');
    }
    final result = await _processBatch(batch, onProgress: report);
    await savePosition(batch, finalResult: true);
    return GmailScanResult(
      scannedMessageCount: baseCount + result.scannedMessageCount,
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
              'nel campione analizzato; non costituisce prova di registrazione',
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
