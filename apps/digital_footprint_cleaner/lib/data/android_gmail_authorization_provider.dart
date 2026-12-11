import 'dart:async';

import 'package:flutter/services.dart';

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


/// Live metadata-only scan progress returned by the Android bridge.
class GmailSenderMetadataProgress {
  const GmailSenderMetadataProgress({
    required this.scannedMessageCount,
    required this.distinctSenderDomainCount,
    this.estimatedMessageCount,
  });

  final int scannedMessageCount;
  final int? estimatedMessageCount;
  final int distinctSenderDomainCount;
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

/// Bounded Gmail scan result. No message identifiers or message content exist
/// in this model or cross the platform channel.
class GmailSenderMetadataScan {
  const GmailSenderMetadataScan({
    required this.authorizedEmail,
    required this.scannedMessageCount,
    required this.truncated,
    required this.senderDomains,
    required this.linkDomains,
  });

  final String authorizedEmail;
  final int scannedMessageCount;
  final bool truncated;
  final List<GmailSenderDomainAggregate> senderDomains;
  final List<GmailLinkDomainAggregate> linkDomains;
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
          final domains = event['distinctSenderDomainCount'];
          if (scanned is! int || domains is! int ||
              (estimated != null && estimated is! int)) {
            return;
          }
          onProgress(
            GmailSenderMetadataProgress(
              scannedMessageCount: scanned,
              estimatedMessageCount: estimated is int ? estimated : null,
              distinctSenderDomainCount: domains,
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
    final authorizedEmail = response['authorizedEmail'];
    final scanned = response['scannedMessageCount'];
    final truncated = response['truncated'];
    final rawDomains = response['senderDomains'];
    final rawLinkDomains = response['linkDomains'];
    if (authorizedEmail is! String ||
        authorizedEmail.trim().toLowerCase() != email.toLowerCase() ||
        scanned is! int ||
        scanned < 0 ||
        scanned > maxMessages ||
        truncated is! bool ||
        rawDomains is! List ||
        rawLinkDomains is! List) {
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

    return GmailSenderMetadataScan(
      authorizedEmail: authorizedEmail.trim(),
      scannedMessageCount: scanned,
      truncated: truncated,
      senderDomains: List.unmodifiable(domains),
      linkDomains: List.unmodifiable(linkDomains),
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
