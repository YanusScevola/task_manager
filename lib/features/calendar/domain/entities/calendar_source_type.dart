enum CalendarSourceType {
  local('Local'),
  google('Google'),
  apple('Apple'),
  outlook('Outlook');

  const CalendarSourceType(this.label);

  final String label;

  static CalendarSourceType fromName(String value) {
    return CalendarSourceType.values.firstWhere(
      (item) => item.name == value,
      orElse: () => CalendarSourceType.local,
    );
  }
}
