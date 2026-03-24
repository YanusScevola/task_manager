import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_sync_provider.dart';

abstract class ConfigDrivenSyncProvider implements CalendarSyncProvider {
  const ConfigDrivenSyncProvider();

  String get clientId;

  @override
  Future<CalendarSyncSource> describeSource({
    required bool enabled,
    DateTime? lastSyncedAt,
  }) async {
    final available = clientId.isNotEmpty;
    return CalendarSyncSource(
      sourceType: sourceType,
      enabled: enabled,
      connected: available,
      availability: available
          ? SyncAvailability.ready
          : SyncAvailability.requiresConfiguration,
      accountLabel: available ? '${sourceType.label} API configured' : null,
      lastSyncedAt: lastSyncedAt,
    );
  }

  @override
  Future<List<CalendarTask>> importEvents({
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    if (clientId.isEmpty) {
      return const <CalendarTask>[];
    }
    return fetchConfiguredRange(rangeStart: rangeStart, rangeEnd: rangeEnd);
  }

  Future<List<CalendarTask>> fetchConfiguredRange({
    required DateTime rangeStart,
    required DateTime rangeEnd,
  });

  @override
  Future<void> upsertEvent(CalendarTask task) async {
    if (clientId.isEmpty) {
      return;
    }
  }

  @override
  Future<void> deleteEvent(CalendarTask task) async {
    if (clientId.isEmpty) {
      return;
    }
  }
}
