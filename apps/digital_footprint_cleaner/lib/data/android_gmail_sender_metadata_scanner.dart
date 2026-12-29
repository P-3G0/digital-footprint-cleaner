import 'android_gmail_authorization_provider.dart';
import '../domain/gmail_scan_coordinator.dart' as scan;
import '../domain/account_finding.dart';

/// Adapts the native Android reader to the domain scan boundary.
/// A cancelled Google consent returns null and is propagated unchanged.
class AndroidGmailSenderMetadataScanner implements scan.ResumableGmailScanner {
  AndroidGmailSenderMetadataScanner(this._provider);

  final AndroidGmailAuthorizationProvider _provider;

  @override
  Future<scan.GmailSenderScanBatch?> scanSenderDomains({
    required String expectedEmail,
    required int maxMessages,
    required int lookbackDays,
    scan.GmailScanProgressCallback? onProgress,
    int? beforeEpochSeconds,
    String? resumePageToken,
  }) async {
    final result = await _provider.scanSenderMetadata(
      expectedEmail: expectedEmail,
      maxMessages: maxMessages,
      lookbackDays: lookbackDays,
      beforeEpochSeconds: beforeEpochSeconds,
      resumePageToken: resumePageToken,
      onProgress: onProgress == null
          ? null
          : (progress) => onProgress(
                scan.GmailScanProgress(
                  scannedMessageCount: progress.scannedMessageCount,
                  estimatedMessageCount: progress.estimatedMessageCount,
                  distinctDomainCount: progress.distinctDomainCount,
                  checkpoint: progress.checkpoint == null ? null : _convert(progress.checkpoint!),
                ),
              ),
    );
    return result == null ? null : _convert(result);
  }

  scan.GmailSenderScanBatch _convert(GmailSenderMetadataScan result) {
    return scan.GmailSenderScanBatch(
      scannedMessageCount: result.scannedMessageCount,
      truncated: result.truncated,
      interrupted: result.interrupted,
      pageBoundary: result.pageBoundary,
      nextPageToken: result.nextPageToken,
      senderDomains: result.senderDomains
          .map(
            (item) => scan.GmailSenderDomainAggregate(
              domain: item.domain,
              messageCount: item.messageCount,
              latestMessageAt: item.latestMessageAt,
            ),
          )
          .toList(growable: false),
      linkDomains: result.linkDomains
          .map(
            (item) => scan.GmailLinkDomainAggregate(
              domain: item.domain,
              messageCount: item.messageCount,
              latestMessageAt: item.latestMessageAt,
            ),
          )
          .toList(growable: false),
      semanticSignals: result.semanticSignals
          .map(
            (item) => scan.GmailSemanticSignalAggregate(
              domain: item.domain,
              category: switch (item.category) {
                'ACCOUNT_LIFECYCLE' =>
                  MessageSemanticCategory.accountLifecycle,
                'ACCOUNT_SECURITY' =>
                  MessageSemanticCategory.accountSecurity,
                'TRANSACTIONAL' =>
                  MessageSemanticCategory.transactional,
                'MARKETING' => MessageSemanticCategory.marketing,
                _ => throw StateError('Unsupported Gmail semantic category.'),
              },
              messageCount: item.messageCount,
              latestMessageAt: item.latestMessageAt,
            ),
          )
          .toList(growable: false),
    );
  }
}
