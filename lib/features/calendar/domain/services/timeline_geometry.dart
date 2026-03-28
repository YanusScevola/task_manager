import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:task_manager_app/core/utils/date_time_extensions.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';

const timelineDefaultBufferedPageCount = 1;
const timelineInteractiveBufferedPageCount = 6;

double timelinePixelsPerMinuteForMode(CalendarViewMode mode) {
  switch (mode) {
    case CalendarViewMode.hours:
      return 3.2;
    case CalendarViewMode.day:
      return 2.0;
    case CalendarViewMode.week:
      return 0.18;
    case CalendarViewMode.month:
      return 0.07;
    case CalendarViewMode.year:
      return 0.0085;
  }
}

double _timelinePixelsPerMinuteForYearSegmentEnd() {
  final monthScale = timelinePixelsPerMinuteForMode(CalendarViewMode.month);
  final yearScale = timelinePixelsPerMinuteForMode(CalendarViewMode.year);
  // Continue the month -> year zoom ratio one more segment so Year still has room
  // to zoom out after the mode switch happens at its left boundary.
  return (yearScale * yearScale) / monthScale;
}

double timelinePixelsPerMinuteForZoomLevel(double zoomLevel) {
  final clamped = clampCalendarZoomLevel(zoomLevel);
  final segmentWidth =
      (CalendarViewMode.values.length - 1) / CalendarViewMode.values.length;
  final lowerIndex = (clamped / segmentWidth).floor().clamp(
    0,
    CalendarViewMode.values.length - 1,
  );
  final upperIndex = math.min(
    lowerIndex + 1,
    CalendarViewMode.values.length - 1,
  );
  final lowerMode = CalendarViewMode.values[lowerIndex];
  final lowerValue = timelinePixelsPerMinuteForMode(lowerMode);
  final segmentStart = lowerIndex * segmentWidth;
  final t = ((clamped - segmentStart) / segmentWidth).clamp(0.0, 1.0);
  if (lowerIndex == upperIndex) {
    final yearEndValue = _timelinePixelsPerMinuteForYearSegmentEnd();
    return lowerValue + (yearEndValue - lowerValue) * t;
  }
  final upperMode = CalendarViewMode.values[upperIndex];
  final upperValue = timelinePixelsPerMinuteForMode(upperMode);
  return lowerValue + (upperValue - lowerValue) * t;
}

Duration timelineTaskSnapStepForMode(CalendarViewMode mode) {
  switch (mode) {
    case CalendarViewMode.hours:
      return const Duration(minutes: 15);
    case CalendarViewMode.day:
      return const Duration(minutes: 30);
    case CalendarViewMode.week:
      return const Duration(hours: 2);
    case CalendarViewMode.month:
      return const Duration(hours: 6);
    case CalendarViewMode.year:
      return const Duration(days: 1);
  }
}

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

class TimelinePage {
  const TimelinePage({
    required this.anchor,
    required this.start,
    required this.end,
    required this.label,
  });

  final DateTime anchor;
  final DateTime start;
  final DateTime end;
  final String label;

  Duration get duration => end.difference(start);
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
    required this.currentPrimarySegments,
    required this.secondarySegments,
    required this.pages,
    required this.currentPageIndex,
  });

  final CalendarViewMode mode;
  final DateTime start;
  final DateTime end;
  final Duration slot;
  final Duration minLabelStep;
  final String label;
  final double pixelsPerMinute;
  final List<HeaderSegment> primarySegments;
  final List<HeaderSegment> currentPrimarySegments;
  final List<HeaderSegment> secondarySegments;
  final List<TimelinePage> pages;
  final int currentPageIndex;

  TimelinePage get currentPage => pages[currentPageIndex];

  Duration get totalDuration => end.difference(start);

  double get width => totalDuration.inMinutes * pixelsPerMinute;

  double get currentPageStartOffset =>
      currentPage.start.difference(start).inMinutes * pixelsPerMinute;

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
    final step = timelineTaskSnapStepForMode(mode);
    final minutes = dateTime.difference(start).inMinutes;
    final snappedMinutes = (minutes / step.inMinutes).round() * step.inMinutes;
    return start.add(Duration(minutes: snappedMinutes));
  }

  Duration deltaForPixels(double dx) {
    return Duration(minutes: (dx / pixelsPerMinute).round());
  }

  static TimelineGeometry fromAnchor(
    CalendarViewMode mode,
    DateTime anchor, {
    int bufferedPageCount = timelineDefaultBufferedPageCount,
  }) {
    return fromPages(
      mode,
      initialPagesForAnchor(mode, anchor, bufferedPageCount: bufferedPageCount),
      bufferedPageCount,
    );
  }

  static TimelineGeometry fromPages(
    CalendarViewMode mode,
    List<TimelinePage> pages,
    int currentPageIndex,
  ) {
    assert(pages.isNotEmpty);
    assert(currentPageIndex >= 0 && currentPageIndex < pages.length);
    final start = pages.first.start;
    final end = pages.last.end;
    final currentPage = pages[currentPageIndex];
    switch (mode) {
      case CalendarViewMode.hours:
        return _build(
          mode: mode,
          start: start,
          end: end,
          slot: const Duration(minutes: 15),
          minLabelStep: const Duration(minutes: 15),
          label: currentPage.label,
          pixelsPerMinute: timelinePixelsPerMinuteForMode(mode),
          primarySegments: _daySegments(start, end, DateFormat('MMMM d, y')),
          currentPrimarySegments: _daySegments(
            currentPage.start,
            currentPage.end,
            DateFormat('MMMM d, y'),
          ),
          secondarySegments: _segments(
            start,
            end,
            const Duration(minutes: 15),
            DateFormat('HH:mm'),
          ),
          pages: pages,
          currentPageIndex: currentPageIndex,
        );
      case CalendarViewMode.day:
        return _build(
          mode: mode,
          start: start,
          end: end,
          slot: const Duration(minutes: 15),
          minLabelStep: const Duration(hours: 1),
          label: currentPage.label,
          pixelsPerMinute: timelinePixelsPerMinuteForMode(mode),
          primarySegments: _daySegments(start, end, DateFormat('MMMM d, y')),
          currentPrimarySegments: _daySegments(
            currentPage.start,
            currentPage.end,
            DateFormat('MMMM d, y'),
          ),
          secondarySegments: _segments(
            start,
            end,
            const Duration(hours: 1),
            DateFormat('HH:mm'),
          ),
          pages: pages,
          currentPageIndex: currentPageIndex,
        );
      case CalendarViewMode.week:
        return _build(
          mode: mode,
          start: start,
          end: end,
          slot: const Duration(hours: 1),
          minLabelStep: const Duration(days: 1),
          label: currentPage.label,
          pixelsPerMinute: timelinePixelsPerMinuteForMode(mode),
          primarySegments: _monthSegments(start, end, DateFormat('MMMM y')),
          currentPrimarySegments: _monthSegments(
            currentPage.start,
            currentPage.end,
            DateFormat('MMMM y'),
          ),
          secondarySegments: _segments(
            start,
            end,
            const Duration(days: 1),
            DateFormat('d'),
          ),
          pages: pages,
          currentPageIndex: currentPageIndex,
        );
      case CalendarViewMode.month:
        return _build(
          mode: mode,
          start: start,
          end: end,
          slot: const Duration(days: 1),
          minLabelStep: const Duration(days: 1),
          label: currentPage.label,
          pixelsPerMinute: timelinePixelsPerMinuteForMode(mode),
          primarySegments: _monthSegments(start, end, DateFormat('MMMM y')),
          currentPrimarySegments: _monthSegments(
            currentPage.start,
            currentPage.end,
            DateFormat('MMMM y'),
          ),
          secondarySegments: _segments(
            start,
            end,
            const Duration(days: 1),
            DateFormat('d'),
          ),
          pages: pages,
          currentPageIndex: currentPageIndex,
        );
      case CalendarViewMode.year:
        return _build(
          mode: mode,
          start: start,
          end: end,
          slot: const Duration(days: 1),
          minLabelStep: const Duration(days: 30),
          label: currentPage.label,
          pixelsPerMinute: timelinePixelsPerMinuteForMode(mode),
          primarySegments: _monthSegments(start, end, DateFormat('MMMM y')),
          currentPrimarySegments: _monthSegments(
            currentPage.start,
            currentPage.end,
            DateFormat('MMMM y'),
          ),
          secondarySegments: _monthDaySegments(start, end, const [
            8,
            15,
            22,
          ]),
          pages: pages,
          currentPageIndex: currentPageIndex,
        );
    }
  }

  static List<TimelinePage> initialPagesForAnchor(
    CalendarViewMode mode,
    DateTime anchor, {
    int bufferedPageCount = timelineDefaultBufferedPageCount,
  }) {
    final pages = <TimelinePage>[];
    for (
      var offset = -bufferedPageCount;
      offset <= bufferedPageCount;
      offset++
    ) {
      pages.add(pageFor(mode, _shiftAnchorByPages(mode, anchor, offset)));
    }
    return pages;
  }

  static TimelineGeometry _build({
    required CalendarViewMode mode,
    required DateTime start,
    required DateTime end,
    required Duration slot,
    required Duration minLabelStep,
    required String label,
    required double pixelsPerMinute,
    required List<HeaderSegment> primarySegments,
    required List<HeaderSegment> currentPrimarySegments,
    required List<HeaderSegment> secondarySegments,
    required List<TimelinePage> pages,
    required int currentPageIndex,
  }) {
    return TimelineGeometry(
      mode: mode,
      start: start,
      end: end,
      slot: slot,
      minLabelStep: minLabelStep,
      label: label,
      pixelsPerMinute: pixelsPerMinute,
      primarySegments: primarySegments,
      currentPrimarySegments: currentPrimarySegments,
      secondarySegments: secondarySegments,
      pages: pages,
      currentPageIndex: currentPageIndex,
    );
  }

  static TimelinePage pageFor(CalendarViewMode mode, DateTime anchor) {
    switch (mode) {
      case CalendarViewMode.hours:
        final start = anchor.startOfHour.subtract(const Duration(hours: 2));
        final end = start.add(const Duration(hours: 6));
        return TimelinePage(
          anchor: anchor.startOfHour,
          start: start,
          end: end,
          label:
              '${DateFormat('EEE, MMM d').format(start)}  ${DateFormat('HH:mm').format(start)} - ${DateFormat('HH:mm').format(end)}',
        );
      case CalendarViewMode.day:
        final start = anchor.startOfDay;
        final end = start.add(const Duration(days: 1));
        return TimelinePage(
          anchor: start,
          start: start,
          end: end,
          label: DateFormat('EEEE, MMMM d').format(start),
        );
      case CalendarViewMode.week:
        final start = anchor.startOfWeek;
        final end = start.add(const Duration(days: 7));
        return TimelinePage(
          anchor: start,
          start: start,
          end: end,
          label:
              '${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d, y').format(end.subtract(const Duration(days: 1)))}',
        );
      case CalendarViewMode.month:
        final start = anchor.startOfMonth;
        final end = DateTime(anchor.year, anchor.month + 1);
        return TimelinePage(
          anchor: start,
          start: start,
          end: end,
          label: DateFormat('MMMM y').format(start),
        );
      case CalendarViewMode.year:
        final start = anchor.startOfYear;
        final end = DateTime(anchor.year + 1);
        return TimelinePage(
          anchor: start,
          start: start,
          end: end,
          label: DateFormat('y').format(start),
        );
    }
  }

  static DateTime _shiftAnchorByPages(
    CalendarViewMode mode,
    DateTime anchor,
    int delta,
  ) {
    if (delta == 0) {
      return anchor;
    }
    var shifted = anchor;
    for (var index = 0; index < delta.abs(); index++) {
      shifted = delta.isNegative
          ? moveAnchorBackwardForMode(mode, shifted)
          : moveAnchorForwardForMode(mode, shifted);
    }
    return shifted;
  }

  static DateTime moveAnchorForwardForMode(
    CalendarViewMode mode,
    DateTime anchor,
  ) {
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

  static DateTime moveAnchorBackwardForMode(
    CalendarViewMode mode,
    DateTime anchor,
  ) {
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

  static List<HeaderSegment> _segments(
    DateTime start,
    DateTime end,
    Duration step,
    DateFormat format,
  ) {
    final segments = <HeaderSegment>[];
    var cursor = start;
    while (cursor.isBefore(end)) {
      final next = step.inDays > 0
          ? DateTime(cursor.year, cursor.month, cursor.day + step.inDays)
          : cursor.add(step);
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
    return moveAnchorForwardForMode(mode, anchor);
  }

  DateTime moveAnchorBackward(DateTime anchor) {
    return moveAnchorBackwardForMode(mode, anchor);
  }

  double minimumWidthForDuration(Duration duration) {
    return math.max(duration.inMinutes * pixelsPerMinute, 56);
  }
}
