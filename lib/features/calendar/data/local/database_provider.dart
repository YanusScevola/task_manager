import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager_app/features/calendar/data/local/app_database.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
