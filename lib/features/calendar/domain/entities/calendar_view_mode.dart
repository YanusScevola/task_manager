enum CalendarViewMode {
  hours('Hours'),
  day('Day'),
  week('Week'),
  month('Month'),
  year('Year');

  const CalendarViewMode(this.label);

  final String label;

  static CalendarViewMode fromName(String value) {
    return CalendarViewMode.values.firstWhere(
      (item) => item.name == value,
      orElse: () => CalendarViewMode.week,
    );
  }
}

double clampCalendarZoomLevel(double zoomLevel) {
  return zoomLevel.clamp(0.0, (CalendarViewMode.values.length - 1).toDouble());
}

CalendarViewMode calendarViewModeForZoomLevel(double zoomLevel) {
  final clamped = clampCalendarZoomLevel(zoomLevel);
  final index = clamped.floor().clamp(0, CalendarViewMode.values.length - 1);
  return CalendarViewMode.values[index];
}
