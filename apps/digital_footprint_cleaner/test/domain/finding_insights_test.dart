import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/finding_insights.dart';
import 'package:flutter_test/flutter_test.dart';

AccountFinding _finding(List<AccountEvidence> evidence, {String category = 'Software'}) =>
    AccountFinding(serviceName: 'Example', primaryDomain: 'example.com',
        category: category, confidence: 0.5, evidence: evidence);

void main() {
  test('a recent promotion does not become an account activity date', () {
    final old = DateTime.utc(2025, 1, 1);
    final recent = DateTime.utc(2026, 12, 10);
    final result = FindingInsights(_finding([
      AccountEvidence(type: EvidenceType.messagePattern, description: 'security',
          semanticCategory: MessageSemanticCategory.accountSecurity, observedAt: old),
      AccountEvidence(type: EvidenceType.messagePattern, description: 'marketing',
          semanticCategory: MessageSemanticCategory.marketing, observedAt: recent),
    ]));
    expect(result.signal, FindingSignal.account);
    expect(result.latestObservedAt, recent);
    expect(result.latestAccountSignalAt, old);
  });

  test('newsletter requires a marketing signal and matching sender domain', () {
    const promotion = AccountEvidence(type: EvidenceType.messagePattern,
        description: 'Marketing', semanticCategory: MessageSemanticCategory.marketing,
        observedValue: 'example.com');
    const unrelated = AccountEvidence(type: EvidenceType.senderDomain,
        description: 'Unrelated', observedValue: 'unrelated.com');
    const sender = AccountEvidence(type: EvidenceType.senderDomain,
        description: 'Sender', observedValue: 'EXAMPLE.COM');
    expect(FindingInsights(_finding([promotion, unrelated])).signal, FindingSignal.weak);
    expect(FindingInsights(_finding([promotion, sender])).signal, FindingSignal.newsletter);
    expect(FindingInsights(_finding([promotion, sender], category: 'Infrastruttura email')).signal,
        FindingSignal.infrastructure);
    expect(FindingInsights(_finding([promotion, sender, const AccountEvidence(
      type: EvidenceType.messagePattern, description: 'Purchase',
      semanticCategory: MessageSemanticCategory.transactional,
    )])).signal, FindingSignal.transaction);
  });

  test('a visit alone is a weak clue', () {
    final insights = FindingInsights(_finding(const [
      AccountEvidence(type: EvidenceType.browserHistory, description: 'Visit',
          observedValue: 'example.com'),
    ]));
    expect(insights.signal, FindingSignal.weak);
    expect(insights.latestAccountSignalAt, isNull);
  });
}
