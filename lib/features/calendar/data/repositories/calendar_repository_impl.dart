import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager_app/features/calendar/data/local/app_database.dart';
import 'package:task_manager_app/features/calendar/data/local/database_provider.dart';
import 'package:task_manager_app/features/calendar/data/sync/apple_calendar_sync_provider.dart';
import 'package:task_manager_app/features/calendar/data/sync/google_calendar_sync_provider.dart';
import 'package:task_manager_app/features/calendar/data/sync/outlook_calendar_sync_provider.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/entities/recurrence_rule.dart';
import 'package:task_manager_app/features/calendar/domain/entities/task_priority.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_repository.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_sync_provider.dart';

final calendarRepositoryProvider = Provider<CalendarRepository>((ref) {
  return CalendarRepositoryImpl(ref.watch(appDatabaseProvider), [
    GoogleCalendarSyncProvider(),
    AppleCalendarSyncProvider(),
    OutlookCalendarSyncProvider(),
  ]);
});

class CalendarRepositoryImpl implements CalendarRepository {
  CalendarRepositoryImpl(this._database, this._providers);

  final AppDatabase _database;
  final List<CalendarSyncProvider> _providers;

  Map<CalendarSourceType, CalendarSyncProvider> get _providerByType {
    return {for (final provider in _providers) provider.sourceType: provider};
  }

  @override
  Stream<List<CalendarTask>> watchTasks() {
    return _database.watchAllTasks().map(
      (rows) =>
          rows.map(_mapTask).toList()
            ..sort((a, b) => a.startDateTime.compareTo(b.startDateTime)),
    );
  }

  @override
  Stream<List<CalendarSyncSource>> watchSyncSources() {
    return _database.watchSourceRows().map(
      (rows) =>
          rows.map(_mapSyncSource).toList()
            ..sort((a, b) => a.sourceType.index.compareTo(b.sourceType.index)),
    );
  }

  @override
  Future<void> seedDemoData() async {
    final existing = await _database.watchAllTasks().first;
    if (existing.isNotEmpty) {
      return;
    }

    final now = DateTime.now();
    final samples = [
      CalendarTask(
        id: 'seed-1',
        title: 'Release planning',
        description: 'Review roadmap milestones and locking sequence.',
        startDateTime: DateTime(now.year, now.month, now.day, 9),
        endDateTime: DateTime(now.year, now.month, now.day, 11, 30),
        isAllDay: false,
        priority: TaskPriority.high,
        recurrenceRule: RecurrenceRule.none,
        sourceType: CalendarSourceType.local,
        createdAt: now,
        updatedAt: now,
      ),
      CalendarTask(
        id: 'seed-2',
        title: 'Design critique',
        description: 'Audit planner UI against timeline references.',
        startDateTime: DateTime(now.year, now.month, now.day + 1, 13),
        endDateTime: DateTime(now.year, now.month, now.day + 1, 15),
        isAllDay: false,
        priority: TaskPriority.medium,
        recurrenceRule: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          interval: 1,
        ),
        sourceType: CalendarSourceType.local,
        createdAt: now,
        updatedAt: now,
      ),
      CalendarTask(
        id: 'seed-3',
        title: 'Quarterly review',
        description: 'Strategic overview for the leadership team.',
        startDateTime: DateTime(now.year, now.month, 1),
        endDateTime: DateTime(now.year, now.month, 4),
        isAllDay: true,
        priority: TaskPriority.low,
        recurrenceRule: RecurrenceRule.none,
        sourceType: CalendarSourceType.local,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    for (final task in samples) {
      await saveTask(task);
    }
  }

  @override
  Future<void> saveTask(CalendarTask task) async {
    await _database.upsertTask(_toCompanion(task));
    final provider = _providerByType[task.sourceType];
    if (provider != null && task.sourceType != CalendarSourceType.local) {
      await provider.upsertEvent(task);
    }
  }

  @override
  Future<void> deleteTask(CalendarTask task) async {
    await _database.deleteTaskById(task.id);
    final provider = _providerByType[task.sourceType];
    if (provider != null && task.sourceType != CalendarSourceType.local) {
      await provider.deleteEvent(task);
    }
  }

  @override
  Future<void> setSourceEnabled(String sourceName, bool enabled) {
    return _database.setSourceEnabled(sourceName, enabled);
  }

  @override
  Future<void> syncRange(DateTime rangeStart, DateTime rangeEnd) async {
    final sources = await _database.watchSourceRows().first;
    for (final row in sources) {
      final source = CalendarSourceType.fromName(row.sourceType);
      if (!row.enabled || source == CalendarSourceType.local) {
        continue;
      }
      final provider = _providerByType[source];
      if (provider == null) {
        continue;
      }
      final imported = await provider.importEvents(
        rangeStart: rangeStart,
        rangeEnd: rangeEnd,
      );
      await _database.replaceExternalTasks(
        source,
        imported.map(_toCompanion).toList(),
      );
      final description = await provider.describeSource(
        enabled: row.enabled,
        lastSyncedAt: DateTime.now(),
      );
      await _database.upsertSource(_toSyncCompanion(description));
    }
  }

  CalendarTask _mapTask(Task row) {
    final recurrenceJson = decodeRecurrenceJson(row.recurrenceJson);
    return CalendarTask(
      id: row.id,
      title: row.title,
      description: row.description,
      startDateTime: DateTime.fromMillisecondsSinceEpoch(row.startMillis),
      endDateTime: DateTime.fromMillisecondsSinceEpoch(row.endMillis),
      isAllDay: row.isAllDay,
      priority: TaskPriority.fromName(row.priority),
      recurrenceRule: recurrenceJson == null
          ? RecurrenceRule.none
          : RecurrenceRule.fromJson(recurrenceJson),
      sourceType: CalendarSourceType.fromName(row.sourceType),
      externalEventId: row.externalEventId,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAtMillis),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAtMillis),
      colorValue: row.colorValue,
    );
  }

  CalendarSyncSource _mapSyncSource(SyncSource row) {
    return CalendarSyncSource(
      sourceType: CalendarSourceType.fromName(row.sourceType),
      enabled: row.enabled,
      connected: row.connected,
      availability: SyncAvailability.values.firstWhere(
        (item) => item.name == row.availability,
        orElse: () => SyncAvailability.unavailable,
      ),
      accountLabel: row.accountLabel,
      lastSyncedAt: row.lastSyncedAtMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.lastSyncedAtMillis!),
    );
  }

  TasksCompanion _toCompanion(CalendarTask task) {
    return TasksCompanion.insert(
      id: task.id,
      title: task.title,
      description: task.description,
      startMillis: task.startDateTime.millisecondsSinceEpoch,
      endMillis: task.endDateTime.millisecondsSinceEpoch,
      isAllDay: task.isAllDay,
      priority: task.priority.name,
      recurrenceJson: Value(encodeRecurrenceJson(task.recurrenceRule.toJson())),
      sourceType: task.sourceType.name,
      externalEventId: Value(task.externalEventId),
      colorValue: Value(task.colorValue),
      createdAtMillis: task.createdAt.millisecondsSinceEpoch,
      updatedAtMillis: task.updatedAt.millisecondsSinceEpoch,
    );
  }

  SyncSourcesCompanion _toSyncCompanion(CalendarSyncSource source) {
    return SyncSourcesCompanion.insert(
      sourceType: source.sourceType.name,
      enabled: Value(source.enabled),
      connected: Value(source.connected),
      availability: source.availability.name,
      accountLabel: Value(source.accountLabel),
      lastSyncedAtMillis: Value(source.lastSyncedAt?.millisecondsSinceEpoch),
    );
  }
}
