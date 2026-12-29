import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/gmail_scan_coordinator.dart';

/// Local encrypted continuation only. No OAuth access/refresh tokens, Gmail
/// message IDs or message content are persisted by this store.
class SecureGmailScanPositionStore implements GmailScanPositionStore {
  SecureGmailScanPositionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;

  String _key(String email) => 'dfc_scan_v1_${sha256.convert(utf8.encode(email.trim().toLowerCase()))}';

  @override
  Future<GmailScanPosition?> read(String verifiedEmail) async {
    final raw = await _storage.read(key: _key(verifiedEmail));
    if (raw == null) return null;
    final data = jsonDecode(raw);
    if (data is! Map || data['before'] is! int || data['processed'] is! int ||
        data['page'] is! String || (data['page'] as String).isEmpty ||
        (data['page'] as String).length > 4096 ||
        (data['processed'] as int) < 0 || (data['before'] as int) <= 0) {
      throw StateError('Invalid scan position. Reset the position before scanning.');
    }
    return GmailScanPosition(beforeEpochSeconds: data['before'] as int,
        processed: data['processed'] as int, nextPageToken: data['page'] as String);
  }

  @override
  Future<void> write(String verifiedEmail, GmailScanPosition position) async {
    if (position.nextPageToken == null || position.nextPageToken!.isEmpty) {
      throw StateError('Missing page cursor.');
    }
    await _storage.write(key: _key(verifiedEmail), value: jsonEncode({
      'before': position.beforeEpochSeconds, 'processed': position.processed,
      'page': position.nextPageToken,
    }));
  }

  @override
  Future<void> clear(String verifiedEmail) =>
      _storage.delete(key: _key(verifiedEmail));
}
