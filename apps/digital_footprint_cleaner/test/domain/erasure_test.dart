import 'package:digital_footprint_cleaner/domain/smart_eraser/erasure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled catalog contains twenty unique sources; all automation denied', () async {
    final catalog = await loadErasureCatalog();
    expect(catalog, hasLength(20));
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
}
