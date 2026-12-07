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
}
