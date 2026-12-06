import 'package:flutter_test/flutter_test.dart';
import 'package:jose/jose.dart';

import 'package:digital_footprint_cleaner/data/google_oidc_id_token_verifier.dart';

void main() {
  group('GoogleOidcIdTokenVerifier', () {
    late _FakeJwksSource jwks;
    late GoogleOidcIdTokenVerifier verifier;

    setUp(() {
      jwks = _FakeJwksSource();
      verifier = GoogleOidcIdTokenVerifier(
        clientId: 'web-client-id.apps.googleusercontent.com',
        jwksSource: jwks,
        clock: () => DateTime.utc(2026, 12, 6, 12),
      );
    });

    test('accepts a signed token with all required Google claims', () async {
      final identity = await verifier.verify(
        idToken: _signToken(_validClaims()),
        requestedEmail: 'owner@example.com',
        expectedNonce: 'fresh-nonce',
      );

      expect(identity.provider, 'google');
      expect(identity.subject, 'google-subject-123');
      expect(identity.email, 'owner@example.com');
    });

    test('rejects a token with an invalid signature', () async {
      final parts = _signToken(_validClaims()).split('.');
      final alteredSignature =
          (parts[2].startsWith('A') ? 'B' : 'A') + parts[2].substring(1);
      final altered = parts[0] + '.' + parts[1] + '.' + alteredSignature;

      await _expectFailure(
        verifier,
        altered,
        'fresh-nonce',
        GoogleIdTokenVerificationFailure.invalidSignature,
      );
    });

    test('rejects a nonce mismatch', () async {
      await _expectFailure(
        verifier,
        _signToken(_validClaims()),
        'different-nonce',
        GoogleIdTokenVerificationFailure.nonceMismatch,
      );
    });

    test('rejects an untrusted audience', () async {
      final claims = _validClaims()..['aud'] = 'another-client-id';
      await _expectFailure(
        verifier,
        _signToken(claims),
        'fresh-nonce',
        GoogleIdTokenVerificationFailure.invalidAudience,
      );
    });

    test('rejects an expired token', () async {
      final claims = _validClaims()
        ..['exp'] =
            DateTime.utc(2026, 12, 6, 11).millisecondsSinceEpoch ~/ 1000;
      await _expectFailure(
        verifier,
        _signToken(claims),
        'fresh-nonce',
        GoogleIdTokenVerificationFailure.expiredToken,
      );
    });

    test('rejects an unverified email', () async {
      final claims = _validClaims()..['email_verified'] = false;
      await _expectFailure(
        verifier,
        _signToken(claims),
        'fresh-nonce',
        GoogleIdTokenVerificationFailure.emailNotVerified,
      );
    });

    test('rejects an email that differs from the requested address', () async {
      final claims = _validClaims()..['email'] = 'other@example.com';
      await _expectFailure(
        verifier,
        _signToken(claims),
        'fresh-nonce',
        GoogleIdTokenVerificationFailure.emailMismatch,
      );
    });


    test('reports key retrieval failures separately from malformed tokens', () async {
      final failingVerifier = GoogleOidcIdTokenVerifier(
        clientId: 'web-client-id.apps.googleusercontent.com',
        jwksSource: _FailingJwksSource(),
        clock: () => DateTime.utc(2026, 12, 6, 12),
      );

      await _expectFailure(
        failingVerifier,
        _signToken(_validClaims()),
        'fresh-nonce',
        GoogleIdTokenVerificationFailure.keyRetrievalFailed,
      );
    });

    test('refreshes keys once when the key ID is not in the cache', () async {
      jwks.keys = <Map<String, Object?>>[];
      jwks.refreshedKeys = <Map<String, Object?>>[_publicJwk];

      final identity = await verifier.verify(
        idToken: _signToken(_validClaims()),
        requestedEmail: 'owner@example.com',
        expectedNonce: 'fresh-nonce',
      );

      expect(identity.email, 'owner@example.com');
      expect(jwks.refreshCalls, 1);
    });
  });
}

Future<void> _expectFailure(
  GoogleOidcIdTokenVerifier verifier,
  String token,
  String nonce,
  GoogleIdTokenVerificationFailure failure,
) async {
  await expectLater(
    verifier.verify(
      idToken: token,
      requestedEmail: 'owner@example.com',
      expectedNonce: nonce,
    ),
    throwsA(
      isA<GoogleIdTokenVerificationException>().having(
        (error) => error.failure,
        'failure',
        failure,
      ),
    ),
  );
}

Map<String, Object?> _validClaims() => <String, Object?>{
      'iss': 'https://accounts.google.com',
      'aud': 'web-client-id.apps.googleusercontent.com',
      'sub': 'google-subject-123',
      'email': 'owner@example.com',
      'email_verified': true,
      'nonce': 'fresh-nonce',
      'iat': DateTime.utc(2026, 12, 6, 11).millisecondsSinceEpoch ~/ 1000,
      'exp': DateTime.utc(2026, 12, 6, 13).millisecondsSinceEpoch ~/ 1000,
    };

String _signToken(Map<String, Object?> claims) {
  final builder = JsonWebSignatureBuilder()..jsonContent = claims;
  builder.addRecipient(
    JsonWebKey.fromJson(_privateJwk),
    algorithm: 'RS256',
  );
  return builder.build().toCompactSerialization();
}

class _FakeJwksSource implements GoogleJwksSource {
  List<Map<String, Object?>> keys = <Map<String, Object?>>[_publicJwk];
  List<Map<String, Object?>>? refreshedKeys;
  int refreshCalls = 0;

  @override
  Future<List<Map<String, Object?>>> loadKeys({
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      refreshCalls++;
      return refreshedKeys ?? keys;
    }
    return keys;
  }
}

const _publicJwk = <String, Object?>{
  'kty': 'RSA',
  'kid': 'test-google-key',
  'use': 'sig',
  'alg': 'RS256',
  'n': 'iaw4QhuxIkCQavnOeBR3A4cp0mbyOcExEjg958qFwoTSXRlDduvT7REZKkOcW0MXE7xFHPF13yMFQCGxYdfbgF2P3qBf7BHn-YB_b6J7iMCh-Keke4__hB6MVUWbOakJUUUy4acszlqLust8sBTub6Rdd1rLqW3Pbohph-EIunkYfMbNypuDknPLLXDOyIl5PpPpZpFI1GnHpvFHY0J63N94KXGudQqblUM_bR1mtbYYLPMLhXNCM02KBvCNPdI-jzKL_ShWf2OQbfZM0c6XtX93lkUOFSt2mhPCqxqC5Ixi0QR5jb4w1vVK8lqym6seRcqxGMk83iSFNGHZmozdNQ',
  'e': 'AQAB',
};

const _privateJwk = <String, Object?>{
  'kty': 'RSA',
  'kid': 'test-google-key',
  'use': 'sig',
  'alg': 'RS256',
  'n': 'iaw4QhuxIkCQavnOeBR3A4cp0mbyOcExEjg958qFwoTSXRlDduvT7REZKkOcW0MXE7xFHPF13yMFQCGxYdfbgF2P3qBf7BHn-YB_b6J7iMCh-Keke4__hB6MVUWbOakJUUUy4acszlqLust8sBTub6Rdd1rLqW3Pbohph-EIunkYfMbNypuDknPLLXDOyIl5PpPpZpFI1GnHpvFHY0J63N94KXGudQqblUM_bR1mtbYYLPMLhXNCM02KBvCNPdI-jzKL_ShWf2OQbfZM0c6XtX93lkUOFSt2mhPCqxqC5Ixi0QR5jb4w1vVK8lqym6seRcqxGMk83iSFNGHZmozdNQ',
  'e': 'AQAB',
  'd': 'BJX2_cS8Xr610MpnZTqRSE3NR9PkB6Z2wvuanEjzsaoI887un1x1n7TtGKpN4ABZGXAxASjN21PoTd2RcgflqN30995xs4RZLMdp90b7RG_eNVEoOnFuenEmDYUXCZGm3M0oR7nw1SLQ-rTif18DHjbkYiBlHkypFy52DW-igcuQUhzO2H9IHvXV1vi01jlljrMr02e0xjtkNvgzl1dYmNhJi-3X2WkAIoDQ1BRf0yciS39-ejIV-R0ZX96QqqOzfkUPduPIG4GgZOnWLztP1cYHE69qDX2A1L3HTsDxAT3aI68SKt5fgCG-7bUIAAaXZj6cEOe_P35139bH56lrwQ',
  'p': 'vqo1WSf5gDGqjB7YEkg470aHHT9kd6zU7SY_OX5nMj-26YXipai9o_NACVSV7ZlspSLQs8IMSx9-2jkejc40Lbp_zswCuKE-v_3RT8LI6yfgbKl85s_2ALrRGYLntdfKkkNSSNy9YZprEe1FUNMUms_H6VgHdzdGnGx7cw9vEOU',
  'q': 'uNla0BHoL3FxjUxzd44B_mgTEYJZPcDzcBi-42DvdheaB0i_BhI2CSoNI-5n0kp-_ToBRo-exAqm4AFtFTllSqX1uzRIzEXXbYQrqVHszhUVgLKO9NsDs0r1ud072-vwNXW_k46UaK73ZNNdp41qIruNAUWlQe33blDpXMIT5hE',
  'dp': 'L7NNnXyOwy-px1yAGjLPa61taDfP3tDyhFIpRy0EjGG8VTgVt_Q7XaUhxDPRPpw_viCzrgVCJhk_F0FrD3cjPr2F9Cq-E4rjtAzALQBCW_KiBw1wHh6xIQWcApHpfmj6WRVWpLv09VI4r0d5K_tjEEgjb5GCbKT7mW7ag7K8yrE',
  'dq': 'rIaxq-IKw70uLqNcYgm48qpQodb3VBvzGnz-LVscJSyCJqpPIGt-467L9O1fGXdObyrkZedGV9NZTVoHZffcAoBDiiaSi5XkK-NgnPhJ_U7Qcv41T3PbUEx2bLOAWxMrb7omxKIfAlXLsd9VWj0zApfqU3WdeJuShPQf2uOJjwE',
  'qi': 'tQy25S-pZKN8vCsjXehtpIo68rlmf5L6jN_IwpRMukE49oV430jbuTcMsM7bu_Oes6pACfNxqwsh0_ujn1iU3rv55UtCslZlzgefSIYX-Xpyj2XFJWc9huU61hHwBwVNHn7w49qYlEgoK1jASNBQ7A1XwnFGSAxB1FCGi_3bPrE',
};

class _FailingJwksSource implements GoogleJwksSource {
  @override
  Future<List<Map<String, Object?>>> loadKeys({bool forceRefresh = false}) {
    throw StateError('simulated key endpoint failure');
  }
}
