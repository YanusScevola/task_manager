// ignore_for_file: deprecated_member_use

import 'package:drift/drift.dart';
import 'package:drift/web.dart';

LazyDatabase openDatabaseConnection() {
  return LazyDatabase(() async => WebDatabase('task_manager_app'));
}
