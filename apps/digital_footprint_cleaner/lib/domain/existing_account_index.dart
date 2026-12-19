import 'account_finding.dart';
import 'service_definition.dart';

/// Look up an existing stored account using the longest known catalog match.
/// Legacy aliases keep their local ID and status; never delete or combine
/// records with potentially conflicting owner decisions.
class ExistingAccountIndex {
  ExistingAccountIndex(Iterable<AccountFinding> findings, this.catalog) {
    for (final finding in findings) {
      final raw = finding.primaryDomain.trim().toLowerCase();
      _exact[raw] = finding;
      final canonical = _canonical(raw);
      _byCanonical.putIfAbsent(canonical, () => finding);
    }
  }

  final List<ServiceDefinition> catalog;
  final _exact = <String, AccountFinding>{};
  final _byCanonical = <String, AccountFinding>{};

  String _canonical(String host) {
    var best = host;
    var longest = 0;
    for (final service in catalog) {
      for (final alias in service.domains) {
        if ((host == alias || host.endsWith('.$alias')) && alias.length > longest) {
          best = service.primaryDomain;
          longest = alias.length;
        }
      }
    }
    return best;
  }

  AccountFinding? find(String domain) {
    final raw = domain.trim().toLowerCase();
    final canonical = _canonical(raw);
    return _exact[raw] ?? _exact[canonical] ?? _byCanonical[canonical];
  }
}
