import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_timeline_orientation.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_viewport_state.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

final calendarPreferencesStoreProvider = Provider<CalendarPreferencesStore>((
  ref,
) {
  return CalendarPreferencesStore();
});

class CalendarPreferencesStore {
  static const _viewModeKey = 'calendar.viewMode';
  static const _zoomKey = 'calendar.zoom';
  static const _anchorKey = 'calendar.anchor';
  static const _orientationKey = 'calendar.orientation';
  static const _horizontalOffsetKey = 'calendar.hOffset';
  static const _verticalOffsetKey = 'calendar.vOffset';

  Future<CalendarViewportState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final mode = CalendarViewMode.fromName(
      prefs.getString(_viewModeKey) ?? CalendarViewMode.week.name,
    );
    final anchorMillis = prefs.getInt(_anchorKey);
    final anchorDate = anchorMillis == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(anchorMillis);
    final timelineOrientation = CalendarTimelineOrientation.fromName(
      prefs.getString(_orientationKey),
    );
    final zoomLevel = clampCalendarZoomLevel(
      prefs.getDouble(_zoomKey) ?? mode.index.toDouble(),
    );
    final geometry = TimelineGeometry.fromAnchor(
      mode,
      anchorDate,
      bufferedPageCount: timelineInteractiveBufferedPageCount,
    );
    final horizontalOffset =
        prefs.getDouble(_horizontalOffsetKey) ??
        geometry.currentPageStartOffset;
    final verticalOffset = prefs.getDouble(_verticalOffsetKey) ?? 0;
    return CalendarViewportState(
      viewMode: mode,
      anchorDate: anchorDate,
      timelineOrientation: timelineOrientation,
      zoomLevel: zoomLevel,
      horizontalOffset: horizontalOffset,
      verticalOffset: verticalOffset,
    );
  }

  Future<void> save(CalendarViewportState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_viewModeKey, state.viewMode.name);
    await prefs.setDouble(_zoomKey, state.zoomLevel);
    await prefs.setInt(_anchorKey, state.anchorDate.millisecondsSinceEpoch);
    await prefs.setString(_orientationKey, state.timelineOrientation.name);
    await prefs.setDouble(_horizontalOffsetKey, state.horizontalOffset);
    await prefs.setDouble(_verticalOffsetKey, state.verticalOffset);
  }
}
