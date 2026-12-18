import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/initial_service_catalog.dart';
import 'package:digital_footprint_cleaner/domain/mailbox_identity.dart';
import 'package:digital_footprint_cleaner/domain/public_discovery.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const discovery = PublicDiscovery(catalog: initialServiceCatalog);

  test('imports browser export locally without retaining URLs, titles or secrets', () {
    final findings = discovery.history('''
{
  "Browser History": [
    {"url": "https://accounts.spotify.com/login?token=secret", "title": "private title"},
    {"url": "https://www.spotify.com/account#private"},
    {"url": "https://accounts.spotify.com/other"},
    {"url": "https://notspotify.com/page"},
    {"url": "file:///private.txt"},
    {"url": "https://user:password@credentials.example.com/"},
    {"url": "http://127.0.0.1/admin"}
  ]
}
''');
    expect(findings.map((item) => item.primaryDomain), ['spotify.com', 'notspotify.com']);
    final spotify = findings.first;
    expect(spotify.serviceName, 'Spotify');
    expect(spotify.status, FindingStatus.needsReview);
    expect(spotify.evidence.map((item) => item.observedValue),
        ['accounts.spotify.com', 'spotify.com']);
    for (final evidence in spotify.evidence) {
      expect(evidence.type, EvidenceType.browserHistory);
      expect(evidence.description, contains('non dimostra'));
      expect(evidence.description, isNot(contains('secret')));
      expect(evidence.description, isNot(contains('private')));
    }
  });

  test('rejects unsupported JSON and oversized imports', () {
    expect(() => discovery.history('{"passwords": []}'), throwsFormatException);
    expect(() => discovery.history(List.filled(PublicDiscovery.maxEntries + 1,
        'https://example.com').join('\n')), throwsFormatException);
  });

  test('exact search encodes the provider-verified address as a single query', () {
    final identity = VerifiedMailboxIdentity.fromValidatedProviderClaims(
      requestedEmail: 'owner+tag@example.com',
      provider: 'google',
      subject: 'verified-subject',
      providerEmail: 'owner+tag@example.com',
      providerEmailVerified: true,
    );
    final query = PublicDiscovery.exactEmailSearch(identity);
    expect(query.scheme, 'https');
    expect(query.host, 'www.google.com');
    expect(query.queryParameters, {'q': '"owner+tag@example.com"'});
  });

  test('merges separate sources and preserves the user deletion decision', () async {
    final repository = InMemoryAccountFindingRepository([]);
    final history = discovery.history('https://www.dropbox.com/home');
    expect(await PublicDiscovery.save(repository, history), 1);
    var found = (await repository.getAll()).single;
    await repository.updateStatus(found, FindingStatus.deletionConfirmed);
    final web = discovery.webResults('https://www.dropbox.com/help?owner=secret');
    expect(await PublicDiscovery.save(repository, web), 0);
    expect(await PublicDiscovery.save(repository, web), 0);
    found = (await repository.getAll()).single;
    expect(found.status, FindingStatus.deletionConfirmed);
    expect(found.evidence.map((e) => e.type), [
      EvidenceType.browserHistory,
      EvidenceType.publicWeb,
    ]);
    expect(found.evidence.last.observedValue, 'dropbox.com');
    expect(found.evidence.last.description, contains('non verificata'));
  });
}
