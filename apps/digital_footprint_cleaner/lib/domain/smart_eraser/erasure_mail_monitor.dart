import '../account_quality.dart';
import 'erasure.dart';

/// Results contain only a catalog domain, a signal type and a timestamp.
class ErasureMailHint {
  const ErasureMailHint(this.domain, this.signal, this.receivedAt);
  final String domain;
  final EmailSignal signal;
  final DateTime receivedAt;

  String get label => switch (signal) {
    EmailSignal.confirmation => 'Possibile conferma da completare',
    EmailSignal.received => 'Possibile ricevuta della richiesta',
    EmailSignal.completion => 'Possibile conferma di cancellazione',
    EmailSignal.cancellationUndo => 'Possibile annullamento della richiesta',
    EmailSignal.unknown => 'Indizio non riconosciuto',
  };
}

class ErasureMailReport {
  const ErasureMailReport({
    required this.hints,
    required this.checkedMessages,
    required this.partial,
  });
  final List<ErasureMailHint> hints;
  final int checkedMessages;
  final bool partial;
}

typedef ErasureMailMonitor = Future<ErasureMailReport?> Function(
  Map<String, DateTime> targets,
);

bool validMonitorDomain(String domain) =>
    domain.length <= 253 &&
    RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$').hasMatch(domain) &&
    !isProtectedAccountDomain(domain);

/// Restrict monitoring to existing, vetted catalog recipes. Unknown and
/// protected domains are never searched as deletion targets.
Map<String, DateTime> buildMonitorTargets({
  required Iterable<({String domain, int version, DateTime consentAt, ErasureState state})> jobs,
  required List<ErasureRecipe> catalog,
}) {
  final targets = <String, DateTime>{};
  for (final job in jobs) {
    if (job.state.terminal || !validMonitorDomain(job.domain) ||
        !catalog.any((recipe) => recipe.domain == job.domain &&
            recipe.version == job.version && recipe.hasOfficialGuide)) continue;
    // Drift may return local DateTime instances even for UTC timestamps.
    // Normalize once at the monitor boundary without changing the instant.
    final consentAt = job.consentAt.toUtc();
    final aliases = {...?catalogServiceFor(job.domain)?.domains, job.domain};
    for (final alias in aliases.where(validMonitorDomain)) {
      final previous = targets[alias];
      if (previous == null || consentAt.isBefore(previous)) targets[alias] = consentAt;
    }
  }
  return targets;
}
