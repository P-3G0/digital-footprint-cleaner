import 'dart:convert';

import '../data/account_finding_repository.dart';
import 'account_finding.dart';
import 'existing_account_index.dart';
import 'initial_service_catalog.dart';
import 'mailbox_identity.dart';
import 'service_definition.dart';

/// Local, opt-in discovery. Never visits the URLs, stores full URLs, or sends
/// an import to a network service.
class PublicDiscovery {
  const PublicDiscovery({required this.catalog});

  final List<ServiceDefinition> catalog;
  static const maxImportBytes = 5 * 1024 * 1024;
  static const maxEntries = 10000;
  static const maxDomains = 1000;

  /// Chrome/Google Takeout BrowserHistory.json, or one web URL per line.
  List<AccountFinding> history(String input) {
    _checkSize(input);
    final text = input.trim();
    if (text.startsWith('{') || text.startsWith('[')) {
      final decoded = jsonDecode(text);
      if (decoded is! Map || decoded['Browser History'] is! List) {
        throw const FormatException('Formato cronologia JSON non supportato.');
      }
      final entries = decoded['Browser History'] as List;
      if (entries.length > maxEntries) {
        throw const FormatException('Troppi record: suddividi l’esportazione.');
      }
      return _build(
        entries.whereType<Map>().map((entry) => entry['url']).whereType<String>(),
        EvidenceType.browserHistory,
      );
    }
    return _build(const LineSplitter().convert(text), EvidenceType.browserHistory);
  }

  /// URLs that the owner manually inspected in results of a public exact-email
  /// search. The app does not independently verify the public occurrence.
  List<AccountFinding> webResults(String input) {
    _checkSize(input);
    return _build(const LineSplitter().convert(input), EvidenceType.publicWeb);
  }

  /// Construct a query only from a provider-verified identity. The caller must
  /// obtain specific consent before opening this URL in an external browser.
  static Uri exactEmailSearch(VerifiedMailboxIdentity identity) {
    final email = identity.email.trim();
    if (!RegExp(r'^[^@\s"]+@[^@\s"]+\.[^@\s"]+$').hasMatch(email)) {
      throw const FormatException('Indirizzo verificato non valido.');
    }
    return Uri.https('www.google.com', '/search', {'q': '"$email"'});
  }

  void _checkSize(String input) {
    if (input.length > maxImportBytes || utf8.encode(input).length > maxImportBytes) {
      throw const FormatException('File troppo grande: massimo 5 MB.');
    }
  }

  List<AccountFinding> _build(Iterable<String> urls, EvidenceType source) {
    final evidenceByDomain = <String, Set<String>>{};
    final services = <String, ServiceDefinition>{};
    var processed = 0;
    for (final url in urls) {
      if (++processed > maxEntries) {
        throw const FormatException('Troppi record: suddividi l’esportazione.');
      }
      final host = _host(url);
      if (host == null) continue;
      ServiceDefinition? best;
      var longest = 0;
      for (final service in catalog) {
        for (final domain in service.domains) {
          if ((host == domain || host.endsWith('.$domain')) &&
              domain.length > longest) {
            best = service;
            longest = domain.length;
          }
        }
      }
      final primary = best?.primaryDomain ?? host;
      if (best != null) services[primary] = best;
      evidenceByDomain.putIfAbsent(primary, () => <String>{}).add(host);
      if (evidenceByDomain.length > maxDomains) {
        throw const FormatException('Troppi domini: suddividi l’esportazione.');
      }
    }

    final detectedAt = DateTime.now();
    return [
      for (final entry in evidenceByDomain.entries)
        AccountFinding(
          serviceName: services[entry.key]?.name ?? entry.key,
          primaryDomain: entry.key,
          category: services[entry.key]?.category ?? 'Dominio/servizio - da verificare',
          confidence: source == EvidenceType.browserHistory ? 0.10 : 0.15,
          evidence: [
            for (final host in entry.value)
              AccountEvidence(
                type: source,
                observedValue: host,
                observedAt: detectedAt,
                description: source == EvidenceType.browserHistory
                    ? 'Dominio $host presente nella cronologia importata. Una visita non dimostra una registrazione o un accesso.'
                    : 'Dominio $host indicato dall’utente dopo una ricerca pubblica della propria email. Corrispondenza non verificata dall’app; non dimostra una registrazione attiva.',
              ),
          ],
        ),
    ];
  }

  String? _host(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        !uri.hasAuthority || uri.userInfo.isNotEmpty) {
      return null;
    }
    var host = uri.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    if (host.length > 253 ||
        !RegExp(r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+$').hasMatch(host)) {
      return null;
    }
    final labels = host.split('.');
    if (labels.any((label) => label.length > 63) ||
        !RegExp(r'[a-z]').hasMatch(labels.last) ||
        const {'local', 'localhost', 'internal', 'lan'}.contains(labels.last)) {
      return null;
    }
    return host;
  }

  /// Merge source evidence into the same local inventory without changing the
  /// owner's review decision or creating duplicates on repeated imports.
  static Future<int> save(
    AccountFindingRepository repository,
    List<AccountFinding> findings, {
    List<ServiceDefinition> catalog = initialServiceCatalog,
  }) async {
    final byDomain = ExistingAccountIndex(await repository.getAll(), catalog);
    var added = 0;
    for (final finding in findings) {
      final key = finding.primaryDomain.toLowerCase();
      final existing = byDomain.find(key);
      if (existing == null) {
        await repository.add(finding);
        added++;
        // The parser emits one finding per canonical domain.
      } else {
        await repository.mergeEvidence(
          existing,
          evidence: finding.evidence,
          confidence: finding.confidence,
        );
      }
    }
    return added;
  }
}
