import 'dart:convert';

import '../domain/gmail_scan_coordinator.dart';
import 'secure_credential_store.dart';

/// Local, mailbox-scoped checkpoint. It stores no OAuth tokens, email messages
/// or message identifiers. A complete *bounded window* is not a full mailbox scan.
class GmailScanCheckpointStore {
  GmailScanCheckpointStore(this._storage);

  static const _key = 'gmail_scan_checkpoints_v1';
  final SecureKeyValueStorage _storage;

  String _mailbox(String verifiedEmail) => verifiedEmail.trim().toLowerCase();

  Future<Map<String, dynamic>> _readAll() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) throw const FormatException('Invalid checkpoint data');
    return decoded;
  }

  Future<DateTime?> read(String verifiedEmail) async {
    final data = await _readAll();
    final value = data[_mailbox(verifiedEmail)];
    return value is String ? DateTime.tryParse(value)?.toUtc() : null;
  }

  /// Conservative rolling window: round up to a day and overlap by one day.
  /// If the checkpoint is outside the supported range, ask for a manual scan.
  static int? daysSince(DateTime? checkpoint, DateTime now) {
    if (checkpoint == null || checkpoint.isAfter(now)) return null;
    final elapsed = now.difference(checkpoint).inMilliseconds;
    final days = (elapsed / Duration.millisecondsPerDay).ceil() + 1;
    return days <= GmailScanCoordinator.lookbackDays ? days : null;
  }

  /// Advance only after successful persistence of an untruncated scan.
  /// A later short scan must not jump over the gap since an earlier checkpoint.
  Future<DateTime?> record(String verifiedEmail, DateTime startedAt, GmailScanResult result) async {
    final all = await _readAll();
    final mailbox = _mailbox(verifiedEmail);
    final raw = all[mailbox];
    final previous = raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
    final start = startedAt.toUtc();
    if (result.truncated || (previous != null && !start.isAfter(previous))) return previous;
    if (previous != null &&
        start.subtract(Duration(days: result.periodDays - 1)).isAfter(previous)) {
      return previous;
    }
    all[mailbox] = start.toIso8601String();
    await _storage.write(key: _key, value: jsonEncode(all));
    return start;
  }

  /// Forget only the local checkpoint, not discovered services or decisions.
  Future<void> reset(String verifiedEmail) async {
    final all = await _readAll();
    all.remove(_mailbox(verifiedEmail));
    await _storage.write(key: _key, value: jsonEncode(all));
  }

  /// Only local advice, never background reading or an automatic notification.
  static bool reviewDue(DateTime checkpoint, DateTime now) =>
      !now.isBefore(checkpoint.add(const Duration(days: 7)));
}
