import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';

abstract class CalendarRepository {
  Stream<List<CalendarTask>> watchTasks();
  Stream<List<CalendarSyncSource>> watchSyncSources();
  Future<void> seedDemoData();
  Future<void> saveTask(CalendarTask task);
  Future<void> deleteTask(CalendarTask task);
  Future<void> setSourceEnabled(String sourceName, bool enabled);
  Future<void> syncRange(DateTime rangeStart, DateTime rangeEnd);
}
