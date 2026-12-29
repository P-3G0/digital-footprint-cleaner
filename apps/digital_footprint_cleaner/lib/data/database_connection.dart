import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

QueryExecutor openDfcDatabase() => driftDatabase(name: 'digital_footprint_cleaner');
