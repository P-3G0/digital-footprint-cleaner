import 'package:flutter_test/flutter_test.dart';
import 'package:digital_footprint_cleaner/domain/account_finding.dart';

void main() {
  group('AccountFinding', () {
    test('defaults to needsReview and preserves evidence', () {
      const evidence = AccountEvidence(
        type: EvidenceType.senderDomain,
        description: 'Sender domain matched the service catalog',
      );

      final finding = AccountFinding(
        serviceName: 'Example Service',
        primaryDomain: 'example.test',
        category: 'Shopping',
        confidence: 0.85,
        evidence: const [evidence],
      );

      expect(finding.status, FindingStatus.needsReview);
      expect(finding.evidence, hasLength(1));
      expect(finding.evidence.single.type, EvidenceType.senderDomain);
    });

    test('copyWith changes status without losing other data', () {
      final finding = AccountFinding(
        serviceName: 'Example Service',
        primaryDomain: 'example.test',
        category: 'Shopping',
        confidence: 0.85,
        evidence: const [],
      );

      final confirmed = finding.copyWith(status: FindingStatus.confirmed);

      expect(confirmed.status, FindingStatus.confirmed);
      expect(confirmed.serviceName, finding.serviceName);
      expect(confirmed.confidence, finding.confidence);
    });

    test('rejects confidence below zero', () {
      expect(
        () => AccountFinding(
          serviceName: 'A',
          primaryDomain: 'a.test',
          category: 'Other',
          confidence: -0.01,
          evidence: const [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects confidence above one', () {
      expect(
        () => AccountFinding(
          serviceName: 'A',
          primaryDomain: 'a.test',
          category: 'Other',
          confidence: 1.01,
          evidence: const [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects non-finite confidence', () {
      for (final value in [double.nan, double.infinity, double.negativeInfinity]) {
        expect(
          () => AccountFinding(
            serviceName: 'A',
            primaryDomain: 'a.test',
            category: 'Other',
            confidence: value,
            evidence: const [],
          ),
          throwsArgumentError,
        );
      }
    });

    test('accepts confidence boundaries', () {
      final minimum = AccountFinding(
        serviceName: 'A',
        primaryDomain: 'a.test',
        category: 'Other',
        confidence: 0,
        evidence: const [],
      );
      final maximum = AccountFinding(
        serviceName: 'B',
        primaryDomain: 'b.test',
        category: 'Other',
        confidence: 1,
        evidence: const [],
      );

      expect(minimum.confidence, 0);
      expect(maximum.confidence, 1);
    });
  });
}
