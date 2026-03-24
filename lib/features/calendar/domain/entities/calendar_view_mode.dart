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
