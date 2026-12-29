import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:drift_sqflite/drift_sqflite.dart';
import 'package:path_provider/path_provider.dart';

/// Android uses the platform SQLite driver rather than a bundled FFI driver.
/// Keep exactly the same database path used by drift_flutter in older releases.
QueryExecutor openDfcDatabase() {
  if (!Platform.isAndroid) {
    return driftDatabase(name: 'digital_footprint_cleaner');
  }
  return LazyDatabase(() async {
    final directory = await getApplicationDocumentsDirectory();
    return SqfliteQueryExecutor(
      path: '${directory.path}/digital_footprint_cleaner.sqlite',
      singleInstance: false,
    );
  });
}
