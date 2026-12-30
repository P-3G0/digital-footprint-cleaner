import 'package:digital_footprint_cleaner/data/android_gmail_authorization_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/digital_footprint_cleaner/gmail_auth');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('pause uses a dedicated native command without credentials', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async { captured = call; return null; });
    await AndroidGmailAuthorizationProvider(channel: channel).requestScanPause();
    expect(captured?.method, 'pauseGmailScan');
    expect(captured?.arguments, isNull);
  });

  test('returns null when the user cancels the Gmail scan consent flow', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => <String, Object?>{
              'authorized': false,
              'cancelled': true,
              'senderDomains': <Object>[],
              'linkDomains': <Object>[],
              'semanticSignals': <Object>[],
            });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    expect(
      await provider.scanSenderMetadata(expectedEmail: 'owner@example.com'),
      isNull,
    );
  });

  test('requests bounded native scan and returns only sender aggregates', () async {
    MethodCall? capturedCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      capturedCall = call;
      return <String, Object?>{
        'authorizedEmail': 'owner@example.com',
        'scannedMessageCount': 2,
        'truncated': false,
        'senderDomains': <Object>[
          <String, Object?>{
            'domain': 'example.org',
            'messageCount': 2,
            'latestMessageAtEpochMillis': 1796812800000,
          },
        ],
        'linkDomains': <Object>[
          <String, Object?>{
            'domain': 'service.example',
            'messageCount': 1,
            'latestMessageAtEpochMillis': 1796812800000,
          },
        ],
        'semanticSignals': <Object>[
          <String, Object?>{
            'domain': 'service.example',
            'category': 'ACCOUNT_LIFECYCLE',
            'messageCount': 1,
            'latestMessageAtEpochMillis': 1796812800000,
          },
        ],
      };
    });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    final scan = await provider.scanSenderMetadata(
      expectedEmail: 'owner@example.com',
      maxMessages: 20,
      lookbackDays: 90,
    );

    expect(capturedCall?.method, 'scanGmailSenderMetadata');
    expect(capturedCall?.arguments, {
      'expectedEmail': 'owner@example.com',
      'maxMessages': 20,
      'lookbackDays': 90,
    });
    expect(scan, isNotNull);
    final result = scan!;
    expect(result.scannedMessageCount, 2);
    expect(result.senderDomains.single.domain, 'example.org');
    expect(result.senderDomains.single.messageCount, 2);
    expect(result.senderDomains.single.latestMessageAt, isNotNull);
    expect(result.linkDomains.single.domain, 'service.example');
    expect(result.linkDomains.single.messageCount, 1);
    expect(result.semanticSignals.single.domain, 'service.example');
    expect(result.semanticSignals.single.category, 'ACCOUNT_LIFECYCLE');
    expect(result.semanticSignals.single.messageCount, 1);
  });

  test('rejects scan bounds outside privacy limits before native call', () async {
    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    await expectLater(
      provider.scanSenderMetadata(
        expectedEmail: 'owner@example.com',
        maxMessages: 501,
      ),
      throwsArgumentError,
    );
    await expectLater(
      provider.scanSenderMetadata(
        expectedEmail: 'owner@example.com',
        lookbackDays: 366,
      ),
      throwsArgumentError,
    );
  });

  test('accepts the expanded 500-message scan cap', () async {
    MethodCall? capturedCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      capturedCall = call;
      return <String, Object?>{
        'authorizedEmail': 'owner@example.com',
        'scannedMessageCount': 500,
        'truncated': true,
        'senderDomains': <Object>[],
              'linkDomains': <Object>[],
              'semanticSignals': <Object>[],
      };
    });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    final scan = await provider.scanSenderMetadata(
      expectedEmail: 'owner@example.com',
      maxMessages: 500,
    );

    expect(capturedCall?.arguments['maxMessages'], 500);
    expect(scan?.scannedMessageCount, 500);
    expect(scan?.truncated, isTrue);
  });

  test('rejects malformed native scan aggregate', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => <String, Object?>{
              'authorizedEmail': 'owner@example.com',
              'scannedMessageCount': 1,
              'truncated': false,
              'senderDomains': <Object>[
                <String, Object?>{
                  'domain': '',
                  'messageCount': 1,
                },
              ],
              'linkDomains': <Object>[],
              'semanticSignals': <Object>[],
            });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    await expectLater(
      provider.scanSenderMetadata(expectedEmail: 'owner@example.com'),
      throwsA(isA<PlatformException>().having(
        (error) => error.code,
        'code',
        'invalid_scan_response',
      )),
    );
  });

  test('requests only the native read-only authorization operation', () async {
    MethodCall? capturedCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      capturedCall = call;
      return <String, Object?>{
        'authorized': true,
        'email': 'owner@example.com',
        'grantedScopes': [gmailReadOnlyScope],
        'accessTokenPresent': true,
      };
    });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    final grant = await provider.authorizeReadOnly(
      expectedEmail: 'owner@example.com',
    );

    expect(capturedCall?.method, 'authorizeGmailReadOnly');
    expect(capturedCall?.arguments, {'expectedEmail': 'owner@example.com'});
    expect(grant?.email, 'owner@example.com');
    expect(grant?.grantedScopes, [gmailReadOnlyScope]);
  });

  test('requests native Google access revocation for the verified account', () async {
    MethodCall? capturedCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      capturedCall = call;
      return null;
    });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    await provider.revokeAccess(email: 'owner@example.com');

    expect(capturedCall?.method, 'revokeGoogleAccess');
    expect(capturedCall?.arguments, {'email': 'owner@example.com'});
  });

  test('rejects revocation without a valid verified email', () async {
    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    await expectLater(
      provider.revokeAccess(email: 'not-an-email'),
      throwsArgumentError,
    );
  });

  test('returns null when the user cancels the consent flow', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => <String, Object?>{
              'authorized': false,
              'cancelled': true,
              'grantedScopes': <String>[],
            });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    expect(
      await provider.authorizeReadOnly(expectedEmail: 'owner@example.com'),
      isNull,
    );
  });

  test('rejects a response without the exact Gmail read-only scope', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => <String, Object?>{
              'authorized': true,
              'email': 'owner@example.com',
              'grantedScopes': <String>['https://www.googleapis.com/auth/gmail.modify'],
              'accessTokenPresent': true,
            });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    await expectLater(
      provider.authorizeReadOnly(expectedEmail: 'owner@example.com'),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'scope_not_granted',
        ),
      ),
    );
  });

  test('rejects authorization for a different mailbox', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => <String, Object?>{
              'authorized': true,
              'email': 'other@example.com',
              'grantedScopes': [gmailReadOnlyScope],
              'accessTokenPresent': true,
            });

    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    await expectLater(
      provider.authorizeReadOnly(expectedEmail: 'owner@example.com'),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'account_mismatch',
        ),
      ),
    );
  });

  test('checks erasure replies from the verified mailbox without requesting send access', () async {
    final date = DateTime.now().toUtc().subtract(const Duration(days: 1));
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      captured = call;
      return {
        'authorizedEmail': 'owner@example.test',
        'checkedMessages': 1,
        'partial': false,
        'hints': [
          {'domain': 'spotify.com', 'signal': 'completion',
           'receivedAtEpochMillis': date.add(const Duration(hours: 1)).millisecondsSinceEpoch},
        ],
      };
    });
    final result = await AndroidGmailAuthorizationProvider(channel: channel).checkErasureMail(
      expectedEmail: 'owner@example.test', targets: {'spotify.com': date},
    );
    expect(captured?.method, 'scanGmailErasureSignals');
    expect(captured?.arguments, {'expectedEmail': 'owner@example.test',
      'targets': {'spotify.com': date.millisecondsSinceEpoch}});
    expect(result!.hints.single.signal.name, 'completion');
  });

  test('rejects hints from another mailbox, unrelated domains and older messages', () async {
    final date = DateTime.now().toUtc().subtract(const Duration(days: 1));
    final provider = AndroidGmailAuthorizationProvider(channel: channel);
    for (final item in [
      {'authorizedEmail': 'other@example.test', 'domain': 'spotify.com', 'time': date.millisecondsSinceEpoch},
      {'authorizedEmail': 'owner@example.test', 'domain': 'unknown.test', 'time': date.millisecondsSinceEpoch},
      {'authorizedEmail': 'owner@example.test', 'domain': 'spotify.com', 'time': date.millisecondsSinceEpoch - 1},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => {
        'authorizedEmail': item['authorizedEmail'], 'checkedMessages': 1, 'partial': false,
        'hints': [{'domain': item['domain'], 'signal': 'completion', 'receivedAtEpochMillis': item['time']}],
      });
      await expectLater(provider.checkErasureMail(expectedEmail: 'owner@example.test',
        targets: {'spotify.com': date}), throwsA(isA<PlatformException>()));
    }
  });

  test('erasure monitor cancellation is not a successful check', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => {'cancelled': true});
    expect(await AndroidGmailAuthorizationProvider(channel: channel).checkErasureMail(
      expectedEmail: 'owner@example.test', targets: {'spotify.com': DateTime.now()},
    ), isNull);
  });
}
