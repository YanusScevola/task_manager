import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:task_manager_app/features/calendar/data/local/database_connection.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';

part 'app_database.g.dart';

class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text()();
  IntColumn get startMillis => integer()();
  IntColumn get endMillis => integer()();
  BoolColumn get isAllDay => boolean()();
  TextColumn get priority => text()();
  TextColumn get recurrenceJson => text().nullable()();
  TextColumn get sourceType => text()();
  TextColumn get externalEventId => text().nullable()();
  IntColumn get colorValue => integer().nullable()();
  IntColumn get createdAtMillis => integer()();
  IntColumn get updatedAtMillis => integer()();
  IntColumn get laneIndex => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SyncSources extends Table {
  TextColumn get sourceType => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  BoolColumn get connected => boolean().withDefault(const Constant(false))();
  TextColumn get availability => text()();
  TextColumn get accountLabel => text().nullable()();
  IntColumn get lastSyncedAtMillis => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {sourceType};
}

@DriftDatabase(tables: [Tasks, SyncSources])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openDatabaseConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _seedSyncSources();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(tasks, tasks.laneIndex);
      }
    },
    beforeOpen: (details) async {
      await _seedSyncSources();
    },
  );

  Stream<List<Task>> watchAllTasks() => select(tasks).watch();

  Future<void> upsertTask(TasksCompanion entry) {
    return into(tasks).insertOnConflictUpdate(entry);
  }

  Future<void> deleteTaskById(String id) {
    return (delete(tasks)..where((tbl) => tbl.id.equals(id))).go();
  }

  Future<void> replaceExternalTasks(
    CalendarSourceType type,
    List<TasksCompanion> entries,
  ) async {
    await transaction(() async {
      await (delete(
        tasks,
      )..where((tbl) => tbl.sourceType.equals(type.name))).go();
      if (entries.isNotEmpty) {
        await batch((batch) => batch.insertAllOnConflictUpdate(tasks, entries));
      }
    });
  }

  Stream<List<SyncSource>> watchSourceRows() => select(syncSources).watch();

  Future<void> upsertSource(SyncSourcesCompanion entry) {
    return into(syncSources).insertOnConflictUpdate(entry);
  }

  Future<void> setSourceEnabled(String sourceName, bool enabled) {
    return (update(syncSources)
          ..where((tbl) => tbl.sourceType.equals(sourceName)))
        .write(SyncSourcesCompanion(enabled: Value(enabled)));
  }

  Future<void> _seedSyncSources() async {
    for (final source in CalendarSourceType.values) {
      final existing = await (select(
        syncSources,
      )..where((tbl) => tbl.sourceType.equals(source.name))).getSingleOrNull();
      if (existing == null) {
        await into(syncSources).insert(
          SyncSourcesCompanion.insert(
            sourceType: source.name,
            availability: source == CalendarSourceType.local
                ? 'ready'
                : 'requiresConfiguration',
          ),
        );
      }
    }
  }
}

Map<String, Object?>? decodeRecurrenceJson(String? rawJson) {
  if (rawJson == null || rawJson.isEmpty) {
    return null;
  }
  final decoded = jsonDecode(rawJson);
  return decoded is Map<String, Object?> ? decoded : null;
}

String? encodeRecurrenceJson(Map<String, Object?>? data) {
  if (data == null) {
    return null;
  }
  return jsonEncode(data);
}
