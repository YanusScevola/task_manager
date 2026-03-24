import 'package:task_manager_app/features/calendar/data/sync/config_driven_sync_provider.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';

class OutlookCalendarSyncProvider extends ConfigDrivenSyncProvider {
  OutlookCalendarSyncProvider();

  @override
  CalendarSourceType get sourceType => CalendarSourceType.outlook;

  @override
  String get clientId =>
      const String.fromEnvironment('OUTLOOK_CALENDAR_CLIENT_ID');

  @override
  Future<List<CalendarTask>> fetchConfiguredRange({
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    return const <CalendarTask>[];
  }
}
