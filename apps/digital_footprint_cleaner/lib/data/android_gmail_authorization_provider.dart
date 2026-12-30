import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/smart_eraser/erasure.dart';
import '../domain/smart_eraser/erasure_mail_monitor.dart';

/// The only Gmail scope requested by the Android authorization POC.
const gmailReadOnlyScope = 'https://www.googleapis.com/auth/gmail.readonly';

/// Result of an explicit Gmail authorization attempt.
/// No OAuth access token is exposed to Dart or persisted by this POC.
class GmailAuthorizationGrant {
  const GmailAuthorizationGrant({
    required this.email,
    required this.grantedScopes,
  });

  final String email;
  final List<String> grantedScopes;
}


/// Live aggregate-only scan progress returned by the Android bridge.
class GmailSenderMetadataProgress {
  const GmailSenderMetadataProgress({
    required this.scannedMessageCount,
    required this.distinctDomainCount,
    this.estimatedMessageCount,
    this.checkpoint,
  });

  final int scannedMessageCount;
  final int? estimatedMessageCount;
  final int distinctDomainCount;
  final GmailSenderMetadataScan? checkpoint;
}

/// One sender-domain aggregate returned by the native metadata-only scan.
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

/// A link-domain aggregate extracted from message bodies on Android.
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

/// A local semantic category aggregated against a domain. The source message
/// text is discarded in Android and never crosses the platform channel.
class GmailSemanticSignalAggregate {
  const GmailSemanticSignalAggregate({
    required this.domain,
    required this.category,
    required this.messageCount,
    this.latestMessageAt,
  });

  final String domain;
  final String category;
  final int messageCount;
  final DateTime? latestMessageAt;
}

/// Bounded Gmail scan result. No message identifiers or message content exist
/// in this model or cross the platform channel.
class GmailSenderMetadataScan {
  const GmailSenderMetadataScan({
    required this.authorizedEmail,
    required this.scannedMessageCount,
    required this.truncated,
    required this.senderDomains,
    required this.linkDomains,
    required this.semanticSignals,
    this.interrupted = false,
    this.nextPageToken,
    this.pageBoundary = false,
  });

  final String? nextPageToken;
  final bool pageBoundary;
  final String authorizedEmail;
  final int scannedMessageCount;
  final bool truncated;
  final bool interrupted;
  final List<GmailSenderDomainAggregate> senderDomains;
  final List<GmailLinkDomainAggregate> linkDomains;
  final List<GmailSemanticSignalAggregate> semanticSignals;
}

/// Android bridge for Google AuthorizationClient.
/// This is intentionally separate from the identity-only OIDC provider.
class AndroidGmailAuthorizationProvider {
  AndroidGmailAuthorizationProvider({
    MethodChannel? channel,
    EventChannel? progressChannel,
  })  : _channel = channel ??
            const MethodChannel(
              'digital_footprint_cleaner/google_identity',
            ),
        _progressChannel = progressChannel ??
            const EventChannel(
              'digital_footprint_cleaner/google_identity/scan_progress',
            );

  final MethodChannel _channel;
  final EventChannel _progressChannel;

  /// The native scan completes its current Gmail page before returning a
  /// continuation. There is no interruption of local database transactions.
  Future<void> requestScanPause() => _channel.invokeMethod<void>('pauseGmailScan');

  /// Only metadata-derived hints from Gmail's read-only API. No body, links,
  /// subject or message ID crosses the platform channel.
  Future<ErasureMailReport?> checkErasureMail({
    required String expectedEmail,
    required Map<String, DateTime> targets,
  }) async {
    final email = expectedEmail.trim();
    if (!email.contains('@') || targets.isEmpty || targets.length > 40 ||
        targets.keys.any((domain) => !validMonitorDomain(domain))) {
      throw ArgumentError('Invalid mailbox or monitoring targets.');
    }
    final response = await _channel.invokeMapMethod<String, Object?>(
      'scanGmailErasureSignals',
      <String, Object>{
        'expectedEmail': email,
        'targets': targets.map((domain, date) =>
            MapEntry(domain, date.millisecondsSinceEpoch)),
      },
    );
    if (response?['cancelled'] == true) return null;
    final authorized = response?['authorizedEmail'];
    final count = response?['checkedMessages'];
    final partial = response?['partial'];
    final rawHints = response?['hints'];
    if (authorized is! String || authorized.toLowerCase() != email.toLowerCase() ||
        count is! int || count < 0 || count > 100 || partial is! bool ||
        rawHints is! List || rawHints.length > 100) {
      throw PlatformException(code: 'invalid_erasure_monitor_response');
    }
    final hints = <ErasureMailHint>[];
    for (final raw in rawHints) {
      if (raw is! Map) {
        throw PlatformException(code: 'invalid_erasure_monitor_response');
      }
      final domain = raw['domain'];
      final signal = raw['signal'];
      final time = raw['receivedAtEpochMillis'];
      if (domain is! String || !targets.containsKey(domain) ||
          signal is! String || time is! int ||
          time < targets[domain]!.millisecondsSinceEpoch ||
          time > DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch) {
        throw PlatformException(code: 'invalid_erasure_monitor_response');
      }
      final kinds = EmailSignal.values.where((kind) =>
          kind != EmailSignal.unknown && kind.name == signal);
      if (kinds.isEmpty) {
        throw PlatformException(code: 'invalid_erasure_monitor_response');
      }
      hints.add(ErasureMailHint(domain, kinds.single,
          DateTime.fromMillisecondsSinceEpoch(time, isUtc: true)));
    }
    return ErasureMailReport(
      hints: List.unmodifiable(hints), checkedMessages: count, partial: partial,
    );
  }

  Future<void> revokeAccess({required String email}) async {
    final account = email.trim();
    if (account.isEmpty || !account.contains('@')) {
      throw ArgumentError.value(
        email,
        'email',
        'A verified email address is required.',
      );
    }
    await _channel.invokeMethod<void>(
      'revokeGoogleAccess',
      <String, Object>{'email': account},
    );
  }

  Future<GmailSenderMetadataScan?> scanSenderMetadata({
    required String expectedEmail,
    int maxMessages = 500,
    int lookbackDays = 365,
    int? beforeEpochSeconds,
    String? resumePageToken,
    void Function(GmailSenderMetadataProgress progress)? onProgress,
  }) async {
    final email = expectedEmail.trim();
    if (email.isEmpty || !email.contains('@')) {
      throw ArgumentError.value(
        expectedEmail,
        'expectedEmail',
        'A verified email address is required.',
      );
    }
    if (maxMessages < 1 || maxMessages > 500) {
      throw ArgumentError.value(maxMessages, 'maxMessages', 'Must be 1..500.');
    }
    if (lookbackDays < 1 || lookbackDays > 365) {
      throw ArgumentError.value(lookbackDays, 'lookbackDays', 'Must be 1..365.');
    }

    StreamSubscription<dynamic>? progressSubscription;
    if (onProgress != null) {
      progressSubscription = _progressChannel.receiveBroadcastStream().listen(
        (event) {
          if (event is! Map) return;
          final scanned = event['scannedMessageCount'];
          final estimated = event['estimatedMessageCount'];
          final domains = event['distinctDomainCount'];
          if (scanned is! int || domains is! int ||
              (estimated != null && estimated is! int)) {
            return;
          }
          GmailSenderMetadataScan? checkpoint;
          final rawCheckpoint = event['checkpoint'];
          if (rawCheckpoint is Map) {
            try {
              checkpoint = _parseScanResponse(rawCheckpoint, email, maxMessages);
              if (checkpoint.scannedMessageCount != scanned) checkpoint = null;
            } on PlatformException {
              // Ignore malformed intermediate events; validate the final result independently.
            }
          }
          onProgress(
            GmailSenderMetadataProgress(
              scannedMessageCount: scanned,
              estimatedMessageCount: estimated is int ? estimated : null,
              distinctDomainCount: domains,
              checkpoint: checkpoint,
            ),
          );
        },
        onError: (_) {},
      );
    }

    late final Map<String, Object?>? response;
    try {
      response = await _channel.invokeMapMethod<String, Object?>(
        'scanGmailSenderMetadata',
        <String, Object>{
          'expectedEmail': email,
          'maxMessages': maxMessages,
          'lookbackDays': lookbackDays,
          if (beforeEpochSeconds != null) 'beforeEpochSeconds': beforeEpochSeconds,
          if (resumePageToken != null) 'resumePageToken': resumePageToken,
        },
      );
    } finally {
      await progressSubscription?.cancel();
    }
    if (response == null) {
      throw PlatformException(
        code: 'invalid_scan_response',
        message: 'Gmail returned no scan result.',
      );
    }
    if (response['cancelled'] == true) return null;
    return _parseScanResponse(response, email, maxMessages);
  }

  GmailSenderMetadataScan _parseScanResponse(Map response, String email, int maxMessages) {
    final authorizedEmail = response['authorizedEmail'];
    final scanned = response['scannedMessageCount'];
    final truncated = response['truncated'];
    final interrupted = response['interrupted'] ?? false;
    final nextPageToken = response['nextPageToken'];
    final pageBoundary = response['pageBoundary'] ?? false;
    final rawDomains = response['senderDomains'];
    final rawLinkDomains = response['linkDomains'];
    final rawSemanticSignals = response['semanticSignals'];
    if (authorizedEmail is! String ||
        authorizedEmail.trim().toLowerCase() != email.toLowerCase() ||
        scanned is! int ||
        scanned < 0 ||
        scanned > maxMessages ||
        truncated is! bool ||
        interrupted is! bool ||
        pageBoundary is! bool ||
        (nextPageToken != null && (nextPageToken is! String || nextPageToken.trim().isEmpty || nextPageToken.length > 4096)) ||
        rawDomains is! List ||
        rawLinkDomains is! List ||
        rawSemanticSignals is! List) {
      throw PlatformException(
        code: 'invalid_scan_response',
        message: 'Gmail returned an invalid scan result.',
      );
    }

    final domains = <GmailSenderDomainAggregate>[];
    for (final item in rawDomains) {
      if (item is! Map) {
        throw PlatformException(
          code: 'invalid_scan_response',
          message: 'Gmail returned invalid sender metadata.',
        );
      }
      final domain = item['domain'];
      final count = item['messageCount'];
      final latest = item['latestMessageAtEpochMillis'];
      if (domain is! String ||
          domain.isEmpty ||
          count is! int ||
          count < 1 ||
          (latest != null && latest is! int)) {
        throw PlatformException(
          code: 'invalid_scan_response',
          message: 'Gmail returned invalid sender metadata.',
        );
      }
      domains.add(
        GmailSenderDomainAggregate(
          domain: domain,
          messageCount: count,
          latestMessageAt: latest is int
              ? DateTime.fromMillisecondsSinceEpoch(latest, isUtc: true)
              : null,
        ),
      );
    }

    final linkDomains = <GmailLinkDomainAggregate>[];
    for (final item in rawLinkDomains) {
      if (item is! Map) {
        throw PlatformException(
          code: 'invalid_scan_response',
          message: 'Gmail returned invalid link metadata.',
        );
      }
      final domain = item['domain'];
      final count = item['messageCount'];
      final latest = item['latestMessageAtEpochMillis'];
      if (domain is! String ||
          domain.isEmpty ||
          count is! int ||
          count < 1 ||
          count > scanned ||
          (latest != null && latest is! int)) {
        throw PlatformException(
          code: 'invalid_scan_response',
          message: 'Gmail returned invalid link metadata.',
        );
      }
      linkDomains.add(
        GmailLinkDomainAggregate(
          domain: domain,
          messageCount: count,
          latestMessageAt: latest is int
              ? DateTime.fromMillisecondsSinceEpoch(latest, isUtc: true)
              : null,
        ),
      );
    }

    const allowedSemanticCategories = <String>{
      'ACCOUNT_LIFECYCLE',
      'ACCOUNT_SECURITY',
      'TRANSACTIONAL',
      'MARKETING',
    };
    final semanticSignals = <GmailSemanticSignalAggregate>[];
    for (final item in rawSemanticSignals) {
      if (item is! Map) {
        throw PlatformException(
          code: 'invalid_scan_response',
          message: 'Gmail returned invalid semantic metadata.',
        );
      }
      final domain = item['domain'];
      final category = item['category'];
      final count = item['messageCount'];
      final latest = item['latestMessageAtEpochMillis'];
      if (domain is! String ||
          domain.isEmpty ||
          category is! String ||
          !allowedSemanticCategories.contains(category) ||
          count is! int ||
          count < 1 ||
          count > scanned ||
          (latest != null && latest is! int)) {
        throw PlatformException(
          code: 'invalid_scan_response',
          message: 'Gmail returned invalid semantic metadata.',
        );
      }
      semanticSignals.add(
        GmailSemanticSignalAggregate(
          domain: domain,
          category: category,
          messageCount: count,
          latestMessageAt: latest is int
              ? DateTime.fromMillisecondsSinceEpoch(latest, isUtc: true)
              : null,
        ),
      );
    }

    return GmailSenderMetadataScan(
      authorizedEmail: authorizedEmail.trim(),
      scannedMessageCount: scanned,
      truncated: truncated,
      interrupted: interrupted,
      pageBoundary: pageBoundary,
      nextPageToken: nextPageToken as String?,
      senderDomains: List.unmodifiable(domains),
      linkDomains: List.unmodifiable(linkDomains),
      semanticSignals: List.unmodifiable(semanticSignals),
    );
  }

  Future<GmailAuthorizationGrant?> authorizeReadOnly({
    required String expectedEmail,
  }) async {
    final email = expectedEmail.trim();
    if (email.isEmpty || !email.contains('@')) {
      throw ArgumentError.value(
        expectedEmail,
        'expectedEmail',
        'A verified email address is required.',
      );
    }

    final response = await _channel.invokeMapMethod<String, Object?>(
      'authorizeGmailReadOnly',
      <String, Object>{'expectedEmail': email},
    );
    if (response == null) {
      throw PlatformException(
        code: 'invalid_authorization_response',
        message: 'Google returned no authorization result.',
      );
    }
    if (response['cancelled'] == true) return null;
    if (response['authorized'] != true ||
        response['accessTokenPresent'] != true) {
      throw PlatformException(
        code: 'invalid_authorization_response',
        message: 'Gmail authorization was not confirmed.',
      );
    }

    final grantedScopes = (response['grantedScopes'] as List<Object?>?)
            ?.whereType<String>()
            .toList(growable: false) ??
        const <String>[];
    if (!grantedScopes.contains(gmailReadOnlyScope)) {
      throw PlatformException(
        code: 'scope_not_granted',
        message: 'The Gmail read-only scope was not granted.',
      );
    }

    final authorizedEmail = response['email'];
    if (authorizedEmail is! String ||
        authorizedEmail.trim().toLowerCase() != email.toLowerCase()) {
      throw PlatformException(
        code: 'account_mismatch',
        message: 'The authorized account does not match the verified address.',
      );
    }

    return GmailAuthorizationGrant(
      email: authorizedEmail.trim(),
      grantedScopes: grantedScopes,
    );
  }
}
