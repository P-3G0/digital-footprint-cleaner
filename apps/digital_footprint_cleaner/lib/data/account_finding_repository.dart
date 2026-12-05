import '../domain/account_classifier.dart';
import '../domain/account_finding.dart';
import '../domain/initial_service_catalog.dart';

/// Local contract for reading and updating discovered accounts.
///
/// Implementations can later be backed by SQLite without coupling the UI
/// to a specific storage engine.
abstract interface class AccountFindingRepository {
  List<AccountFinding> getAll();

  void updateStatus(int index, FindingStatus status);
}

/// In-memory implementation used until persistent local storage is added.
class InMemoryAccountFindingRepository implements AccountFindingRepository {
  InMemoryAccountFindingRepository(Iterable<AccountFinding> initialFindings)
      : _findings = List<AccountFinding>.of(initialFindings);

  final List<AccountFinding> _findings;

  @override
  List<AccountFinding> getAll() => List<AccountFinding>.unmodifiable(_findings);

  @override
  void updateStatus(int index, FindingStatus status) {
    if (index < 0 || index >= _findings.length) {
      throw RangeError.index(index, _findings, 'index');
    }

    _findings[index] = _findings[index].copyWith(status: status);
  }
}

/// Creates the clearly labelled sample data shown in the prototype.
AccountFindingRepository createDemoAccountFindingRepository() {
  final findings = const AccountClassifier(
    catalog: initialServiceCatalog,
  ).classify(const [
    AccountEvidence(
      type: EvidenceType.senderDomain,
      description: 'Dominio mittente corrispondente al catalogo',
      observedValue: 'spotify.com',
    ),
    AccountEvidence(
      type: EvidenceType.linkDomain,
      description: 'Dominio di un collegamento corrispondente al catalogo',
      observedValue: 'https://www.dropbox.com/account',
    ),
  ]);

  return InMemoryAccountFindingRepository(findings);
}
