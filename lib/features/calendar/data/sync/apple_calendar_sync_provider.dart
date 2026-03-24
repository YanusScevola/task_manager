import 'package:flutter/foundation.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_sync_provider.dart';

class AppleCalendarSyncProvider implements CalendarSyncProvider {
  AppleCalendarSyncProvider();

  @override
  CalendarSourceType get sourceType => CalendarSourceType.apple;

  bool get _supportedPlatform =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  Future<CalendarSyncSource> describeSource({
    required bool enabled,
    DateTime? lastSyncedAt,
  }) async {
    return CalendarSyncSource(
      sourceType: sourceType,
      enabled: enabled,
      connected: false,
      availability: _supportedPlatform
          ? SyncAvailability.requiresConfiguration
          : SyncAvailability.platformLimited,
      lastSyncedAt: lastSyncedAt,
    );
  }

  @override
  Future<List<CalendarTask>> importEvents({
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    // TODO(v1): Bridge to EventKit via platform channels on iOS/macOS.
    return const <CalendarTask>[];
  }

  @override
  Future<void> upsertEvent(CalendarTask task) async {
    // TODO(v1): Push updates to Apple Calendar once the EventKit bridge exists.
  }

  @override
  Future<void> deleteEvent(CalendarTask task) async {
    // TODO(v1): Delete remote Apple events after EventKit bridge is wired.
  }
}
