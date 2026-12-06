import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:digital_footprint_cleaner/data/google_identity_runtime.dart';
import 'package:digital_footprint_cleaner/domain/google_mailbox_linker.dart';
import 'package:digital_footprint_cleaner/data/google_oidc_id_token_verifier.dart';

void main() {
  group('GoogleIdentityRuntime', () {
    test('does not create an Android provider for other platforms', () {
      expect(
        GoogleIdentityRuntime.createForCurrentPlatform(
          isWeb: false,
          platform: TargetPlatform.windows,
          webClientId: 'web-client-id',
        ),
        isNull,
      );
    });

    test('does not create a provider when the Web client ID is missing', () {
      expect(
        GoogleIdentityRuntime.createForCurrentPlatform(
          isWeb: false,
          platform: TargetPlatform.android,
          webClientId: ' ',
        ),
        isNull,
      );
    });

    test('composes the Android identity flow when configured', () {
      final linker = GoogleIdentityRuntime.createForCurrentPlatform(
        isWeb: false,
        platform: TargetPlatform.android,
        webClientId: 'web-client-id.apps.googleusercontent.com',
        jwksSource: _FakeJwksSource(),
      );

      expect(linker, isA<GoogleMailboxLinker>());
    });

    test('does not enable Android login in a Web build', () {
      expect(
        GoogleIdentityRuntime.createForCurrentPlatform(
          isWeb: true,
          platform: TargetPlatform.android,
          webClientId: 'web-client-id',
        ),
        isNull,
      );
    });
  });
}

class _FakeJwksSource implements GoogleJwksSource {
  @override
  Future<List<Map<String, Object?>>> loadKeys({
    bool forceRefresh = false,
  }) async =>
      const [];
}
