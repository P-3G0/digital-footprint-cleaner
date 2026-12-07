import 'package:digital_footprint_cleaner/data/android_credential_manager_identity_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(
    'digital_footprint_cleaner/google_identity_test',
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('passes a fresh nonce and server client ID to native bridge', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return 'opaque-id-token';
    });

    final provider = AndroidCredentialManagerIdentityProvider(
      serverClientId: 'web-client-id',
      channel: channel,
    );

    final token = await provider.authenticate(nonce: 'fresh-nonce');

    expect(token, 'opaque-id-token');
    expect(calls, hasLength(1));
    expect(calls.single.method, 'authenticate');
    expect(calls.single.arguments, {
      'nonce': 'fresh-nonce',
      'serverClientId': 'web-client-id',
    });
  });

  test('preserves native cancellation code for phase-specific diagnosis', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'google_sign_in_fallback_cancelled',
      );
    });

    final provider = AndroidCredentialManagerIdentityProvider(
      serverClientId: 'web-client-id',
      channel: channel,
    );

    await expectLater(
      provider.authenticate(nonce: 'fresh-nonce'),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'google_sign_in_fallback_cancelled',
        ),
      ),
    );
  });

  test('rejects empty nonce before invoking native code', () async {
    var called = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      called = true;
      return 'unused';
    });

    final provider = AndroidCredentialManagerIdentityProvider(
      serverClientId: 'web-client-id',
      channel: channel,
    );

    await expectLater(
      provider.authenticate(nonce: ' '),
      throwsArgumentError,
    );
    expect(called, isFalse);
  });

  test('rejects missing server client ID before invoking native code', () async {
    var called = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      called = true;
      return 'unused';
    });

    final provider = AndroidCredentialManagerIdentityProvider(
      serverClientId: ' ',
      channel: channel,
    );

    await expectLater(
      provider.authenticate(nonce: 'fresh-nonce'),
      throwsStateError,
    );
    expect(called, isFalse);
  });

  test('clears native Credential Manager session on sign out', () async {
    String? calledMethod;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calledMethod = call.method;
      return null;
    });

    final provider = AndroidCredentialManagerIdentityProvider(
      serverClientId: 'web-client-id',
      channel: channel,
    );

    await provider.signOut();

    expect(calledMethod, 'clearCredentialState');
  });
}
