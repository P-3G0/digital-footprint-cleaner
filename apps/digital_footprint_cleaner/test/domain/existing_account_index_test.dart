import 'package:digital_footprint_cleaner/domain/account_finding.dart';
import 'package:digital_footprint_cleaner/domain/existing_account_index.dart';
import 'package:digital_footprint_cleaner/domain/initial_service_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

AccountFinding _finding(String host, FindingStatus status) => AccountFinding(
  serviceName: host, primaryDomain: host, category: 'Unknown', confidence: 0.1,
  evidence: const [], status: status,
);

void main() {
  test('legacy aliases match a known brand without matching lookalikes', () {
    final old = _finding('chatgpt.com', FindingStatus.kept);
    final index = ExistingAccountIndex([old], initialServiceCatalog);
    expect(index.find('openai.com'), same(old));
    expect(index.find('mail.openai.com'), same(old));
    expect(index.find('openai.com.example.net'), isNull);
  });
  test('different existing decisions are preserved, exact records take precedence', () {
    final kept = _finding('chatgpt.com', FindingStatus.kept);
    final pending = _finding('openai.com', FindingStatus.removalPending);
    final index = ExistingAccountIndex([kept, pending], initialServiceCatalog);
    expect(index.find('chatgpt.com'), same(kept));
    expect(index.find('openai.com'), same(pending));
  });
}
