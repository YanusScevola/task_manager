enum CalendarTimelineOrientation {
  horizontal,
  vertical;

  static CalendarTimelineOrientation fromName(String? value) {
    return CalendarTimelineOrientation.values.firstWhere(
      (orientation) => orientation.name == value,
      orElse: () => CalendarTimelineOrientation.horizontal,
    );
  }
}
