import 'package:digital_footprint_cleaner/domain/initial_service_catalog.dart';
import 'package:digital_footprint_cleaner/domain/removal_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every initial service has an explicitly typed provider route', () {
    for (final service in initialServiceCatalog) {
      final route = removalRouteForDomain(service.primaryDomain);
      expect(route, isNotNull, reason: service.name);
      final uri = Uri.parse(route!.url);
      expect(uri.scheme, 'https');
      expect(uri.userInfo, isEmpty);
      expect(route.note, isNotEmpty);
      if (route.helpUrl != null) {
        expect(Uri.parse(route.helpUrl!).scheme, 'https');
      }
    }
  });

  test('correct regional and subdomain matches, never lookalikes or URLs', () {
    expect(removalRouteForDomain(' MAIL.SPOTIFY.COM ')?.url,
        'https://www.spotify.com/account/close/');
    expect(removalRouteForDomain('amazon.it')?.url,
        'https://www.amazon.it/privacy/data-deletion');
    expect(removalRouteForDomain('amazon.com')?.url,
        'https://www.amazon.com/privacy/data-deletion');
    for (final host in ['spotify.com.evil.example', 'notspotify.com',
      'https://spotify.com', 'user@spotify.com', 'evil..spotify.com',
      'foo/spotify.com', 'example.org', '']) {
      expect(removalRouteForDomain(host), isNull, reason: host);
    }
  });

  test('no false promise of direct deletion and extra caution for main identities', () {
    expect(removalRouteForDomain('spotify.com')?.kind, RemovalRouteKind.direct);
    expect(removalRouteForDomain('netflix.com')?.kind, RemovalRouteKind.settings);
    expect(removalRouteForDomain('tiktok.com')?.kind, RemovalRouteKind.guide);
    expect(removalRouteForDomain('instagram.com')?.kind, RemovalRouteKind.untested);
    for (final domain in ['google.com', 'microsoft.com', 'apple.com', 'paypal.com']) {
      expect(removalRouteForDomain(domain)?.requiresCaution, isTrue);
    }
  });
}
