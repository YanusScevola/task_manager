import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';

LazyDatabase openDatabaseConnection() {
  return LazyDatabase(() async {
    await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    final directory = await getApplicationDocumentsDirectory();
    final file = File(p.join(directory.path, 'task_manager.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
