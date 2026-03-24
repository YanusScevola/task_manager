extension DateTimeExtensions on DateTime {
  DateTime get startOfHour => DateTime(year, month, day, hour);

  DateTime get startOfDay => DateTime(year, month, day);

  DateTime get startOfWeek {
    final weekdayOffset = weekday - DateTime.monday;
    return startOfDay.subtract(Duration(days: weekdayOffset));
  }

  DateTime get startOfMonth => DateTime(year, month);

  DateTime get startOfYear => DateTime(year);

  DateTime addMonths(int count) {
    final zeroBasedMonth = month - 1 + count;
    final nextYear = year + zeroBasedMonth ~/ 12;
    final nextMonth = zeroBasedMonth % 12 + 1;
    final clampedDay = day.clamp(1, DateTime(nextYear, nextMonth + 1, 0).day);
    return DateTime(
      nextYear,
      nextMonth,
      clampedDay,
      hour,
      minute,
      second,
      millisecond,
      microsecond,
    );
  }

  DateTime addYears(int count) {
    final nextYear = year + count;
    final clampedDay = day.clamp(1, DateTime(nextYear, month + 1, 0).day);
    return DateTime(
      nextYear,
      month,
      clampedDay,
      hour,
      minute,
      second,
      millisecond,
      microsecond,
    );
  }

  bool overlaps(DateTime otherStart, DateTime otherEnd) {
    return isBefore(otherEnd) && otherStart.isBefore(this);
  }
}
