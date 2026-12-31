import 'package:digital_footprint_cleaner/domain/smart_eraser/erasure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_footprint_cleaner/domain/smart_eraser/erasure_mail_monitor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled catalog contains twenty-one unique sources; all automation denied', () async {
    final catalog = await loadErasureCatalog();
    expect(catalog, hasLength(21));
    expect(catalog.every((r) => !r.allowsAutomation), isTrue);
    expect(catalog.where((r) => r.policy == 'prohibited'), hasLength(3));
  });

  test('opening a guide cannot mark a closure; terminal states cannot restart', () {
    expect(canTransition(ErasureState.prepared, ErasureState.reportedErased), isFalse);
    expect(canTransition(ErasureState.waitingProvider, ErasureState.reportedErased), isTrue);
    expect(canTransition(ErasureState.reportedErased, ErasureState.prepared), isFalse);
  });

  test('alias rejects email, arbitrary URLs and empty labels', () {
    expect(normalizeAccountLabel(' Personale 1 '), 'personale 1');
    for (final s in ['', 'me@example.com', 'https://example.com']) {
      expect(() => normalizeAccountLabel(s), throwsFormatException);
    }
  });

  test('email hints distinguish confirmation from undo; never change job', () {
    expect(classifyErasureSubject('Confirm account deletion'), EmailSignal.confirmation);
    expect(classifyErasureSubject('Cancel your deletion request'), EmailSignal.cancellationUndo);
    expect(classifyErasureSubject('Your account has been deleted'), EmailSignal.completion);
    expect(classifyErasureSubject('Your request was received'), EmailSignal.received);
    expect(classifyErasureSubject('Welcome'), EmailSignal.unknown);
  });

  test('monitor only covers nonterminal, current, documented routes and known aliases', () async {
    final catalog = await loadErasureCatalog();
    final now = DateTime.utc(2026, 12, 30);
    final targets = buildMonitorTargets(catalog: catalog, jobs: [
      (domain: 'experteer.it', version: 1, consentAt: now, state: ErasureState.prepared),
      (domain: 'spotify.com', version: 1, consentAt: now, state: ErasureState.reportedClosed),
      (domain: 'duolingo.com', version: 0, consentAt: now, state: ErasureState.prepared),
      (domain: 'unknown.example', version: 0, consentAt: now, state: ErasureState.prepared),
      (domain: 'google.com', version: 1, consentAt: now, state: ErasureState.prepared),
    ]);
    expect(targets, {'experteer.it': now, 'experteer.com': now});
    expect(validMonitorDomain('google.com'), isFalse);
    expect(validMonitorDomain('spotify.com OR from:attacker.test'), isFalse);
  });

  test('monitor normalizes database timestamps and keeps earliest consent per alias', () async {
    final catalog = await loadErasureCatalog();
    final earlier = DateTime.utc(2026, 12, 30, 10);
    final later = earlier.add(const Duration(hours: 2));
    final targets = buildMonitorTargets(catalog: catalog, jobs: [
      (domain: 'spotify.com', version: 1, consentAt: later, state: ErasureState.prepared),
      (domain: 'spotify.com', version: 1, consentAt: earlier.toLocal(), state: ErasureState.prepared),
    ]);
    expect(targets, {'spotify.com': earlier});
    expect(targets['spotify.com']!.isUtc, isTrue);
  });

  test('Experteer official privacy composer prepares but does not send', () async {
    final recipe = (await loadErasureCatalog()).firstWhere((r) => r.domain == 'experteer.it');
    final uri = privacyComposerUri(recipe, verifiedEmail: 'owner@example.test')!;
    expect(uri.scheme, 'mailto');
    expect(uri.path, 'privacy@experteer.it');
    expect(uri.queryParameters['body'], contains('owner@example.test'));
    expect(privacyComposerUri(ErasureRecipe.unlisted('unknown.example', 'Unknown')), isNull);
  });
}
