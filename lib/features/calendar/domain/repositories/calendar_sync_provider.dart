import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';

abstract class CalendarSyncProvider {
  CalendarSourceType get sourceType;

  Future<CalendarSyncSource> describeSource({
    required bool enabled,
    DateTime? lastSyncedAt,
  });

  Future<List<CalendarTask>> importEvents({
    required DateTime rangeStart,
    required DateTime rangeEnd,
  });

  Future<void> upsertEvent(CalendarTask task);

  Future<void> deleteEvent(CalendarTask task);
}
