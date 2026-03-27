import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

double resizeDragSensitivityForMode(CalendarViewMode mode) {
  switch (mode) {
    case CalendarViewMode.hours:
    case CalendarViewMode.day:
    case CalendarViewMode.week:
    case CalendarViewMode.month:
    case CalendarViewMode.year:
      return 1;
  }
}

Duration resizeSnapStepForMode(CalendarViewMode mode) {
  return timelineTaskSnapStepForMode(mode);
}

DateTime snapResizeDateTime({
  required TimelineGeometry geometry,
  required DateTime dateTime,
}) {
  final step = resizeSnapStepForMode(geometry.mode);
  final minutes = dateTime.difference(geometry.start).inMinutes;
  final snappedMinutes = (minutes / step.inMinutes).round() * step.inMinutes;
  return geometry.start.add(Duration(minutes: snappedMinutes));
}

DateTime minimumResizeStart(DateTime nextEnd, CalendarViewMode mode) {
  return nextEnd.subtract(resizeSnapStepForMode(mode));
}

DateTime minimumResizeEnd(DateTime nextStart, CalendarViewMode mode) {
  return nextStart.add(resizeSnapStepForMode(mode));
}
