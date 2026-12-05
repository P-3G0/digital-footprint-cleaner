import 'package:digital_footprint_cleaner/data/account_finding_repository.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InMemoryAccountFindingRepository', () {
    test('returns an immutable snapshot of the initial findings', () async {
      final repository = InMemoryAccountFindingRepository([
        AccountFinding(
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [],
        ),
      ]);

      final findings = await repository.getAll();

      expect(findings, hasLength(1));
      expect(findings.first.serviceName, 'Spotify');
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

    test('adds a finding through the repository contract', () async {
      final repository = InMemoryAccountFindingRepository([]);

      await repository.add(
        AccountFinding(
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [
            AccountEvidence(
              type: EvidenceType.senderDomain,
              description: 'Sender domain matched',
              observedValue: 'spotify.com',
            ),
          ],
        ),
      );

      final findings = await repository.getAll();
      expect(findings, hasLength(1));
      expect(findings.single.serviceName, 'Spotify');
      expect(findings.single.evidence.single.observedValue, 'spotify.com');
    });

    test('rejects adding a finding that already has a persisted identity', () async {
      final repository = InMemoryAccountFindingRepository([]);

      await expectLater(
        repository.add(
          AccountFinding(
            id: 7,
            serviceName: 'Spotify',
            primaryDomain: 'spotify.com',
            category: 'Streaming',
            confidence: 0.8,
            evidence: const [],
          ),
        ),
        throwsStateError,
      );

      expect(await repository.getAll(), isEmpty);
    });

    test('updates the status using the finding identity', () async {
      final repository = InMemoryAccountFindingRepository([
        AccountFinding(
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [],
        ),
      ]);

      final finding = (await repository.getAll()).single;
      await repository.updateStatus(finding, FindingStatus.confirmed);

      expect(
        (await repository.getAll()).first.status,
        FindingStatus.confirmed,
      );
    });

    test('updates only the selected finding when service identities repeat', () async {
      final repository = InMemoryAccountFindingRepository([
        AccountFinding(
          serviceName: 'Shared service',
          primaryDomain: 'shared.example',
          category: 'Test',
          confidence: 0.5,
          evidence: const [],
        ),
        AccountFinding(
          serviceName: 'Shared service',
          primaryDomain: 'shared.example',
          category: 'Test',
          confidence: 0.6,
          evidence: const [],
        ),
      ]);

      final findings = await repository.getAll();
      await repository.updateStatus(findings.first, FindingStatus.confirmed);

      final updated = await repository.getAll();
      expect(updated.first.status, FindingStatus.confirmed);
      expect(updated.last.status, FindingStatus.needsReview);
    });

    test('rejects an ID that does not match the selected finding', () async {
      final repository = InMemoryAccountFindingRepository([
        AccountFinding(
          serviceName: 'Spotify',
          primaryDomain: 'spotify.com',
          category: 'Streaming',
          confidence: 0.8,
          evidence: const [],
        ),
      ]);

      await expectLater(
        repository.updateStatus(
          AccountFinding(
            id: 1,
            serviceName: 'Different service',
            primaryDomain: 'attacker.example',
            category: 'Other',
            confidence: 0.5,
            evidence: const [],
          ),
          FindingStatus.confirmed,
        ),
        throwsStateError,
      );

      expect(
        (await repository.getAll()).single.status,
        FindingStatus.needsReview,
      );
    });

    test('rejects a status update for a missing finding', () async {
      final repository = InMemoryAccountFindingRepository([]);

      await expectLater(
        repository.updateStatus(
          AccountFinding(
            serviceName: 'Missing',
            primaryDomain: 'missing.example',
            category: 'Test',
            confidence: 0.5,
            evidence: const [],
          ),
          FindingStatus.confirmed,
        ),
        throwsStateError,
      );
    });
  });

  test('demo repository contains only the two labelled sample findings',
      () async {
    final findings = await createDemoAccountFindingRepository().getAll();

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
