import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InMemoryAccountFindingRepository', () {
    test('returns an immutable snapshot of the initial findings', () {
      final repository = InMemoryAccountFindingRepository([
        AccountFinding(
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [],
        ),
      ]);

      final findings = repository.getAll();

      expect(findings, hasLength(1));
      expect(findings.single.serviceName, 'Spotify');
      expect(
        () => findings.add(
          AccountFinding(
            serviceName: 'Dropbox',
            primaryDomain: 'dropbox.com',
            category: 'Cloud storage',
            confidence: 0.8,
            evidence: const [],
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test('updates the status of the selected finding', () {
      final repository = InMemoryAccountFindingRepository([
        AccountFinding(
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [],
        ),
      ]);

      repository.updateStatus(0, FindingStatus.confirmed);

      expect(repository.getAll().single.status, FindingStatus.confirmed);
    });

    test('rejects an invalid finding index', () {
      final repository = InMemoryAccountFindingRepository([]);

      expect(
        () => repository.updateStatus(0, FindingStatus.confirmed),
        throwsRangeError,
      );
    });
  });

  test('demo repository contains only the two labelled sample findings', () {
    final findings = createDemoAccountFindingRepository().getAll();

    expect(
      findings.map((finding) => finding.serviceName),
      containsAll(['Spotify', 'Dropbox']),
    );
    expect(findings, hasLength(2));
    expect(
      findings.every((finding) => finding.status == FindingStatus.needsReview),
      isTrue,
    );
  });
}
