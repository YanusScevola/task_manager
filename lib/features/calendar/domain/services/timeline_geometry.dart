import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:task_manager_app/core/utils/date_time_extensions.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';

class HeaderSegment {
  const HeaderSegment({
    required this.label,
    required this.start,
    required this.end,
  });

  final String label;
  final DateTime start;
  final DateTime end;
}

class TimelineGeometry {
  TimelineGeometry({
    required this.mode,
    required this.start,
    required this.end,
    required this.slot,
    required this.minLabelStep,
    required this.label,
    required this.pixelsPerMinute,
    required this.primarySegments,
    required this.secondarySegments,
  });

  final CalendarViewMode mode;
  final DateTime start;
  final DateTime end;
  final Duration slot;
  final Duration minLabelStep;
  final String label;
  final double pixelsPerMinute;
  final List<HeaderSegment> primarySegments;
  final List<HeaderSegment> secondarySegments;

  Duration get totalDuration => end.difference(start);

  double get width => totalDuration.inMinutes * pixelsPerMinute;

  double positionOf(DateTime value) {
    final clamped = value.isBefore(start)
        ? start
        : value.isAfter(end)
        ? end
        : value;
    return clamped.difference(start).inMinutes * pixelsPerMinute;
  }

  DateTime dateTimeForOffset(double dx) {
    final minuteOffset = dx / pixelsPerMinute;
    return start.add(Duration(minutes: minuteOffset.round()));
  }

  DateTime snap(DateTime dateTime) {
    final minutes = dateTime.difference(start).inMinutes;
    final snappedMinutes = (minutes / slot.inMinutes).round() * slot.inMinutes;
    return start.add(Duration(minutes: snappedMinutes));
  }

  Duration deltaForPixels(double dx) {
    return Duration(minutes: (dx / pixelsPerMinute).round());
  }

  static TimelineGeometry fromAnchor(CalendarViewMode mode, DateTime anchor) {
    switch (mode) {
      case CalendarViewMode.hours:
        return _hours(anchor);
      case CalendarViewMode.day:
        return _day(anchor);
      case CalendarViewMode.week:
        return _week(anchor);
      case CalendarViewMode.month:
        return _month(anchor);
      case CalendarViewMode.year:
        return _year(anchor);
    }
  }

  static TimelineGeometry _hours(DateTime anchor) {
    final start = anchor.startOfHour.subtract(const Duration(hours: 2));
    final end = start.add(const Duration(hours: 6));
    return TimelineGeometry(
      mode: CalendarViewMode.hours,
      start: start,
      end: end,
      slot: const Duration(minutes: 15),
      minLabelStep: const Duration(minutes: 15),
      label:
          '${DateFormat('EEE, MMM d').format(start)}  ${DateFormat('HH:mm').format(start)} - ${DateFormat('HH:mm').format(end)}',
      pixelsPerMinute: 3.2,
      primarySegments: _daySegments(start, end, DateFormat('MMMM d, y')),
      secondarySegments: _segments(
        start,
        end,
        const Duration(minutes: 15),
        DateFormat('HH:mm'),
      ),
    );
  }

  static TimelineGeometry _day(DateTime anchor) {
    final start = anchor.startOfDay;
    final end = start.add(const Duration(days: 1));
    return TimelineGeometry(
      mode: CalendarViewMode.day,
      start: start,
      end: end,
      slot: const Duration(minutes: 15),
      minLabelStep: const Duration(hours: 1),
      label: DateFormat('EEEE, MMMM d').format(start),
      pixelsPerMinute: 2.0,
      primarySegments: _daySegments(start, end, DateFormat('MMMM d, y')),
      secondarySegments: _segments(
        start,
        end,
        const Duration(hours: 1),
        DateFormat('HH:mm'),
      ),
    );
  }

  static TimelineGeometry _week(DateTime anchor) {
    final start = anchor.startOfWeek;
    final end = start.add(const Duration(days: 7));
    return TimelineGeometry(
      mode: CalendarViewMode.week,
      start: start,
      end: end,
      slot: const Duration(hours: 1),
      minLabelStep: const Duration(days: 1),
      label:
          '${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d, y').format(end.subtract(const Duration(days: 1)))}',
      pixelsPerMinute: 0.18,
      primarySegments: _monthSegments(start, end, DateFormat('MMMM y')),
      secondarySegments: _segments(
        start,
        end,
        const Duration(days: 1),
        DateFormat('d'),
      ),
    );
  }

  static TimelineGeometry _month(DateTime anchor) {
    final start = anchor.startOfMonth;
    final end = DateTime(anchor.year, anchor.month + 1);
    return TimelineGeometry(
      mode: CalendarViewMode.month,
      start: start,
      end: end,
      slot: const Duration(days: 1),
      minLabelStep: const Duration(days: 1),
      label: DateFormat('MMMM y').format(start),
      pixelsPerMinute: 0.07,
      primarySegments: _monthSegments(start, end, DateFormat('MMMM y')),
      secondarySegments: _segments(
        start,
        end,
        const Duration(days: 1),
        DateFormat('d'),
      ),
    );
  }

  static TimelineGeometry _year(DateTime anchor) {
    final start = anchor.startOfYear;
    final end = DateTime(anchor.year + 1);
    return TimelineGeometry(
      mode: CalendarViewMode.year,
      start: start,
      end: end,
      slot: const Duration(days: 1),
      minLabelStep: const Duration(days: 30),
      label: DateFormat('y').format(start),
      pixelsPerMinute: 0.0085,
      primarySegments: _monthSegments(start, end, DateFormat('MMMM y')),
      secondarySegments: _monthDaySegments(start, end, const [2, 9, 16, 23]),
    );
  }

  static List<HeaderSegment> _segments(
    DateTime start,
    DateTime end,
    Duration step,
    DateFormat format,
  ) {
    final segments = <HeaderSegment>[];
    var cursor = start;
    while (cursor.isBefore(end)) {
      final next = cursor.add(step);
      segments.add(
        HeaderSegment(label: format.format(cursor), start: cursor, end: next),
      );
      cursor = next;
    }
    return segments;
  }

  static List<HeaderSegment> _daySegments(
    DateTime start,
    DateTime end,
    DateFormat format,
  ) {
    return _segmentsByBoundary(
      start,
      end,
      (value) => value.startOfDay.add(const Duration(days: 1)),
      format,
    );
  }

  static List<HeaderSegment> _monthSegments(
    DateTime start,
    DateTime end,
    DateFormat format,
  ) {
    return _segmentsByBoundary(
      start,
      end,
      (value) => DateTime(value.year, value.month + 1),
      format,
    );
  }

  static List<HeaderSegment> _segmentsByBoundary(
    DateTime start,
    DateTime end,
    DateTime Function(DateTime value) nextBoundary,
    DateFormat format,
  ) {
    final segments = <HeaderSegment>[];
    var cursor = start;
    while (cursor.isBefore(end)) {
      final next = nextBoundary(cursor);
      segments.add(
        HeaderSegment(
          label: format.format(cursor),
          start: cursor,
          end: next.isAfter(end) ? end : next,
        ),
      );
      cursor = next;
    }
    return segments;
  }

  static List<HeaderSegment> _monthDaySegments(
    DateTime start,
    DateTime end,
    List<int> days,
  ) {
    final segments = <HeaderSegment>[];
    var cursor = start.startOfMonth;
    while (cursor.isBefore(end)) {
      final nextMonth = DateTime(cursor.year, cursor.month + 1);
      for (final day in days) {
        final value = DateTime(cursor.year, cursor.month, day);
        if (value.isBefore(start) ||
            !value.isBefore(end) ||
            !value.isBefore(nextMonth)) {
          continue;
        }
        segments.add(
          HeaderSegment(
            label: DateFormat('d').format(value),
            start: value,
            end: value.add(const Duration(days: 1)),
          ),
        );
      }
      cursor = nextMonth;
    }
    return segments;
  }

  DateTime moveAnchorForward(DateTime anchor) {
    switch (mode) {
      case CalendarViewMode.hours:
        return anchor.add(const Duration(hours: 6));
      case CalendarViewMode.day:
        return anchor.add(const Duration(days: 1));
      case CalendarViewMode.week:
        return anchor.add(const Duration(days: 7));
      case CalendarViewMode.month:
        return anchor.addMonths(1);
      case CalendarViewMode.year:
        return anchor.addYears(1);
    }
  }

  DateTime moveAnchorBackward(DateTime anchor) {
    switch (mode) {
      case CalendarViewMode.hours:
        return anchor.subtract(const Duration(hours: 6));
      case CalendarViewMode.day:
        return anchor.subtract(const Duration(days: 1));
      case CalendarViewMode.week:
        return anchor.subtract(const Duration(days: 7));
      case CalendarViewMode.month:
        return anchor.addMonths(-1);
      case CalendarViewMode.year:
        return anchor.addYears(-1);
    }
  }

  double minimumWidthForDuration(Duration duration) {
    return math.max(duration.inMinutes * pixelsPerMinute, 56);
  }
}
