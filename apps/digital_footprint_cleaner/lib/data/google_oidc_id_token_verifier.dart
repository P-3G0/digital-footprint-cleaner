import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:jose/jose.dart';

import '../domain/google_mailbox_linker.dart';
import '../domain/mailbox_identity.dart';

enum GoogleIdTokenVerificationFailure {
  malformedToken,
  keyRetrievalFailed,
  unsupportedAlgorithm,
  missingKeyId,
  unknownSigningKey,
  invalidSignature,
  invalidIssuer,
  invalidAudience,
  expiredToken,
  invalidIssuedAt,
  nonceMismatch,
  missingSubject,
  missingEmail,
  emailNotVerified,
  emailMismatch,
}

class GoogleIdTokenVerificationException implements Exception {
  const GoogleIdTokenVerificationException(this.failure);

  final GoogleIdTokenVerificationFailure failure;

  @override
  String toString() => 'GoogleIdTokenVerificationException: ' + failure.name;
}

abstract interface class GoogleJwksSource {
  Future<List<Map<String, Object?>>> loadKeys({bool forceRefresh = false});
}

/// Loads Google's OIDC discovery document and JWKS over HTTPS, pins the
/// discovered JWKS URL to Google's signing-key host/path, and caches keys
/// according to the response max-age (bounded to 1 minute–24 hours).
class GoogleHttpJwksSource implements GoogleJwksSource {
  GoogleHttpJwksSource({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  static final Uri _discoveryUri = Uri.https(
    'accounts.google.com',
    '/.well-known/openid-configuration',
  );
  static const _jwksHost = 'www.googleapis.com';
  static const _jwksPath = '/oauth2/v3/certs';

  final http.Client _client;
  final bool _ownsClient;
  List<Map<String, Object?>>? _cachedKeys;
  DateTime? _cacheExpiresAt;

  @override
  Future<List<Map<String, Object?>>> loadKeys({
    bool forceRefresh = false,
  }) async {
    final cached = _cachedKeys;
    final expiry = _cacheExpiresAt;
    if (!forceRefresh &&
        cached != null &&
        expiry != null &&
        DateTime.now().toUtc().isBefore(expiry)) {
      return cached;
    }

    final discoveryResponse = await _client
        .get(_discoveryUri)
        .timeout(const Duration(seconds: 10));
    if (discoveryResponse.statusCode != 200) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.unknownSigningKey,
      );
    }

    final discovery = _decodeObject(discoveryResponse.body);
    if (discovery['issuer'] != 'https://accounts.google.com') {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.invalidIssuer,
      );
    }

    final jwksUriValue = discovery['jwks_uri'];
    final jwksUri = jwksUriValue is String ? Uri.tryParse(jwksUriValue) : null;
    if (jwksUri == null ||
        jwksUri.scheme != 'https' ||
        jwksUri.host != _jwksHost ||
        jwksUri.path != _jwksPath ||
        jwksUri.userInfo.isNotEmpty ||
        jwksUri.hasQuery ||
        jwksUri.hasFragment) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.unknownSigningKey,
      );
    }

    final jwksResponse = await _client
        .get(jwksUri)
        .timeout(const Duration(seconds: 10));
    if (jwksResponse.statusCode != 200) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.unknownSigningKey,
      );
    }

    final jwks = _decodeObject(jwksResponse.body);
    final rawKeys = jwks['keys'];
    if (rawKeys is! List) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.unknownSigningKey,
      );
    }

    final keys = <Map<String, Object?>>[];
    for (final item in rawKeys) {
      if (item is Map) {
        keys.add(Map<String, Object?>.from(item));
      }
    }
    if (keys.isEmpty) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.unknownSigningKey,
      );
    }

    _cachedKeys = List.unmodifiable(keys);
    _cacheExpiresAt = DateTime.now().toUtc().add(
          _cacheDuration(jwksResponse.headers['cache-control']),
        );
    return _cachedKeys!;
  }

  static Map<String, Object?> _decodeObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw const FormatException('Expected a JSON object.');
    }
    return Map<String, Object?>.from(decoded);
  }

  static Duration _cacheDuration(String? cacheControl) {
    final match = RegExp(r'max-age=(\d+)').firstMatch(cacheControl ?? '');
    final seconds = int.tryParse(match?.group(1) ?? '') ?? 3600;
    return Duration(seconds: seconds.clamp(60, 86400).toInt());
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}

/// Verifies Google's ID token locally before allowing mailbox ownership to be
/// established. It never requests Gmail scopes or sends tokens to a backend.
class GoogleOidcIdTokenVerifier implements GoogleIdTokenVerifier {
  GoogleOidcIdTokenVerifier({
    required this.clientId,
    required GoogleJwksSource jwksSource,
    DateTime Function()? clock,
    this.clockSkew = const Duration(minutes: 2),
  })  : _jwksSource = jwksSource,
        _clock = clock ?? DateTime.now {
    if (clientId.trim().isEmpty) {
      throw ArgumentError.value(clientId, 'clientId', 'Must not be empty.');
    }
    if (clockSkew.isNegative || clockSkew > const Duration(minutes: 5)) {
      throw ArgumentError.value(
        clockSkew,
        'clockSkew',
        'Must be between zero and five minutes.',
      );
    }
  }

  final String clientId;
  final GoogleJwksSource _jwksSource;
  final DateTime Function() _clock;
  final Duration clockSkew;

  @override
  Future<VerifiedMailboxIdentity> verify({
    required String idToken,
    required String requestedEmail,
    required String expectedNonce,
  }) async {
    if (idToken.trim().isEmpty ||
        requestedEmail.trim().isEmpty ||
        expectedNonce.isEmpty) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.malformedToken,
      );
    }

    try {
      late final JsonWebSignature jws;
      try {
        jws = JsonWebSignature.fromCompactSerialization(idToken);
      } catch (_) {
        throw const GoogleIdTokenVerificationException(
          GoogleIdTokenVerificationFailure.malformedToken,
        );
      }
      final header = jws.commonProtectedHeader.toJson();
      if (header['alg'] != 'RS256') {
        throw const GoogleIdTokenVerificationException(
          GoogleIdTokenVerificationFailure.unsupportedAlgorithm,
        );
      }
      final kid = header['kid'];
      if (kid is! String || kid.isEmpty) {
        throw const GoogleIdTokenVerificationException(
          GoogleIdTokenVerificationFailure.missingKeyId,
        );
      }

      late List<Map<String, Object?>> keys;
      try {
        keys = await _jwksSource.loadKeys();
      } catch (_) {
        throw const GoogleIdTokenVerificationException(
          GoogleIdTokenVerificationFailure.keyRetrievalFailed,
        );
      }
      var matchingKeys = _matchingPublicKeys(keys, kid);
      if (matchingKeys.isEmpty) {
        try {
          keys = await _jwksSource.loadKeys(forceRefresh: true);
        } catch (_) {
          throw const GoogleIdTokenVerificationException(
            GoogleIdTokenVerificationFailure.keyRetrievalFailed,
          );
        }
        matchingKeys = _matchingPublicKeys(keys, kid);
      }
      if (matchingKeys.isEmpty) {
        throw const GoogleIdTokenVerificationException(
          GoogleIdTokenVerificationFailure.unknownSigningKey,
        );
      }

      final keyStore = JsonWebKeyStore();
      for (final key in matchingKeys) {
        keyStore.addKey(JsonWebKey.fromJson(key));
      }

      late final JsonWebToken jwt;
      var signatureValid = false;
      try {
        jwt = JsonWebToken.unverified(idToken);
        signatureValid = await jwt.verify(keyStore);
      } catch (_) {
        throw const GoogleIdTokenVerificationException(
          GoogleIdTokenVerificationFailure.invalidSignature,
        );
      }
      if (!signatureValid || jwt.isVerified != true) {
        throw const GoogleIdTokenVerificationException(
          GoogleIdTokenVerificationFailure.invalidSignature,
        );
      }

      final claims = jwt.claims.toJson();
      _validateClaims(
        claims,
        requestedEmail: requestedEmail,
        expectedNonce: expectedNonce,
      );

      return VerifiedMailboxIdentity.fromValidatedProviderClaims(
        requestedEmail: requestedEmail,
        provider: 'google',
        subject: claims['sub'] as String,
        providerEmail: claims['email'] as String,
        providerEmailVerified: claims['email_verified'] as bool,
      );
    } on GoogleIdTokenVerificationException {
      rethrow;
    } on MailboxOwnershipException {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.emailMismatch,
      );
    } catch (_) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.malformedToken,
      );
    }
  }

  List<Map<String, Object?>> _matchingPublicKeys(
    List<Map<String, Object?>> keys,
    String kid,
  ) {
    return keys.where((key) {
      return key['kid'] == kid &&
          key['kty'] == 'RSA' &&
          (key['use'] == null || key['use'] == 'sig') &&
          (key['alg'] == null || key['alg'] == 'RS256') &&
          key['n'] is String &&
          key['e'] is String &&
          key['d'] == null;
    }).toList(growable: false);
  }

  void _validateClaims(
    Map<String, dynamic> claims, {
    required String requestedEmail,
    required String expectedNonce,
  }) {
    final issuer = claims['iss'];
    if (issuer != 'https://accounts.google.com' &&
        issuer != 'accounts.google.com') {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.invalidIssuer,
      );
    }

    final audience = claims['aud'];
    final audiences = audience is String
        ? <String>[audience]
        : audience is List
            ? audience.whereType<String>().toList(growable: false)
            : const <String>[];
    if (!audiences.contains(clientId) ||
        (audiences.length > 1 && claims['azp'] != clientId)) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.invalidAudience,
      );
    }

    final expiry = claims['exp'];
    if (expiry is! num) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.expiredToken,
      );
    }
    final now = _clock().toUtc();
    final expiryTime = DateTime.fromMillisecondsSinceEpoch(
      (expiry * 1000).round(),
      isUtc: true,
    );
    if (!expiryTime.isAfter(now.subtract(clockSkew))) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.expiredToken,
      );
    }

    final issuedAt = claims['iat'];
    if (issuedAt is! num ||
        DateTime.fromMillisecondsSinceEpoch(
          (issuedAt * 1000).round(),
          isUtc: true,
        ).isAfter(now.add(clockSkew))) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.invalidIssuedAt,
      );
    }

    if (!_constantTimeEquals(claims['nonce'], expectedNonce)) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.nonceMismatch,
      );
    }

    final subject = claims['sub'];
    if (subject is! String || subject.trim().isEmpty) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.missingSubject,
      );
    }

    final email = claims['email'];
    if (email is! String || email.trim().isEmpty) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.missingEmail,
      );
    }
    if (claims['email_verified'] != true) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.emailNotVerified,
      );
    }
    if (email.trim().toLowerCase() != requestedEmail.trim().toLowerCase()) {
      throw const GoogleIdTokenVerificationException(
        GoogleIdTokenVerificationFailure.emailMismatch,
      );
    }
  }

  bool _constantTimeEquals(Object? actual, String expected) {
    if (actual is! String) return false;
    var difference = actual.length ^ expected.length;
    final maxLength =
        actual.length > expected.length ? actual.length : expected.length;
    for (var index = 0; index < maxLength; index++) {
      final left = index < actual.length ? actual.codeUnitAt(index) : 0;
      final right = index < expected.length ? expected.codeUnitAt(index) : 0;
      difference |= left ^ right;
    }
    return difference == 0;
  }
}
