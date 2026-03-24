import 'package:task_manager_app/features/calendar/data/sync/config_driven_sync_provider.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';

class GoogleCalendarSyncProvider extends ConfigDrivenSyncProvider {
  GoogleCalendarSyncProvider();

  @override
  CalendarSourceType get sourceType => CalendarSourceType.google;

  @override
  String get clientId =>
      const String.fromEnvironment('GOOGLE_CALENDAR_CLIENT_ID');

  @override
  Future<List<CalendarTask>> fetchConfiguredRange({
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    return const <CalendarTask>[];
  }
}
