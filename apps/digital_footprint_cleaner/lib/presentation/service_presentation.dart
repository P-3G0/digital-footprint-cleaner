import '../domain/account_finding.dart';
import '../domain/initial_service_catalog.dart';
import '../domain/service_definition.dart';

/// Presents local evidence honestly. A catalog match is a brand identification,
/// not a confirmation that this user has an account.
class ServicePresentation {
  const ServicePresentation({
    required this.name,
    required this.category,
    required this.summary,
    required this.isInfrastructure,
  });

  final String name;
  final String category;
  final String summary;
  final bool isInfrastructure;

  factory ServicePresentation.of(AccountFinding finding) {
    final host = finding.primaryDomain.trim().toLowerCase();
    ServiceDefinition? service;
    var bestLength = 0;
    for (final item in initialServiceCatalog) {
      for (final domain in item.domains) {
        if ((host == domain || host.endsWith('.$domain')) &&
            domain.length > bestLength) {
          service = item;
          bestLength = domain.length;
        }
      }
    }
    final infrastructure = finding.category.toLowerCase().contains('infrastruttura');
    final known = service != null;
    final name = service?.name ?? finding.serviceName;
    final category = infrastructure
        ? 'Piattaforma di invio email'
        : switch (service?.category ?? finding.category) {
            'Technology' => 'Tecnologia e account online',
            'Social networks' => 'Social network',
            'Professional networks' => 'Rete professionale',
            'Entertainment' => 'Intrattenimento',
            'Cloud storage' => 'Archiviazione cloud',
            'Shopping' => 'Acquisti online',
            'Payments' => 'Pagamenti',
            'Software' => 'Software',
            'Streaming' => 'Streaming',
            _ => known ? finding.category : 'Servizio non identificato',
          };
    final strong = finding.evidence.any((e) =>
        e.semanticCategory == MessageSemanticCategory.accountLifecycle ||
        e.semanticCategory == MessageSemanticCategory.accountSecurity);
    final sender = finding.evidence.any((e) => e.type == EvidenceType.senderDomain);
    final history = finding.evidence.any((e) => e.type == EvidenceType.browserHistory);
    final summary = infrastructure
        ? 'Potrebbe essere un fornitore che invia email per altri marchi. Non è automaticamente il servizio a cui sei iscritto.'
        : !known
            ? 'Il dominio è stato rilevato, ma il nome del servizio principale non è verificato.'
            : strong
                ? 'Il catalogo identifica il servizio; sono presenti segnali di registrazione o sicurezza. Verifica se l’account ti appartiene.'
                : sender
                    ? 'Il catalogo identifica il servizio da un mittente email. Ricevere messaggi non prova un account.'
                    : history
                        ? 'Il catalogo identifica il servizio dalla cronologia. Una visita non prova un accesso.'
                        : 'Il catalogo identifica il servizio da un indizio. Non è una prova di registrazione.';
    return ServicePresentation(name: name, category: category, summary: summary,
        isInfrastructure: infrastructure);
  }
}

/// Strict single recipient; rejects lists, mailto headers and CR/LF injection.
bool isSingleDeletionContact(String address) =>
    address.length <= 254 &&
    RegExp(r'^[A-Za-z0-9][A-Za-z0-9._+-]*@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+$')
        .hasMatch(address) &&
    !address.contains('..');
