import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

void main() {
  group('TimelineGeometry header segments', () {
    test('hours mode builds a three-page buffer around the current page', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.hours,
        DateTime(2026, 3, 17, 13, 0),
      );

      expect(geometry.pages, hasLength(3));
      expect(geometry.pages[0].end, geometry.currentPage.start);
      expect(geometry.pages[2].start, geometry.currentPage.end);
      expect(geometry.currentPage.label, 'Tue, Mar 17  11:00 - 17:00');
      expect(
        geometry.currentPrimarySegments.single.start,
        geometry.currentPage.start,
      );
      expect(
        geometry.secondarySegments
            .where(
              (segment) => !segment.start.isBefore(geometry.currentPage.start),
            )
            .take(4)
            .map((segment) => segment.label),
        ['11:00', '11:15', '11:30', '11:45'],
      );
    });

    test('day mode keeps the current day in the middle page', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.day,
        DateTime(2026, 3, 17, 13, 0),
      );

      expect(geometry.pages, hasLength(3));
      expect(geometry.currentPage.label, 'Tuesday, March 17');
      expect(geometry.currentPage.start, DateTime(2026, 3, 17));
      expect(
        geometry.currentPrimarySegments.single.start,
        geometry.currentPage.start,
      );
      expect(
        geometry.secondarySegments
            .where(
              (segment) => !segment.start.isBefore(geometry.currentPage.start),
            )
            .take(4)
            .map((segment) => segment.label),
        ['00:00', '01:00', '02:00', '03:00'],
      );
    });

    test('week mode keeps month labels across buffered pages', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.week,
        DateTime(2026, 3, 27),
      );

      expect(geometry.pages, hasLength(3));
      expect(geometry.currentPage.label, 'Mar 23 - Mar 29, 2026');
      expect(geometry.primarySegments.first.label, 'March 2026');
      expect(geometry.currentPrimarySegments.first.label, 'March 2026');
      expect(
        geometry.currentPrimarySegments.first.start,
        geometry.currentPage.start,
      );
      expect(
        geometry.secondarySegments.take(4).map((segment) => segment.label),
        ['16', '17', '18', '19'],
      );
    });

    test('month mode spans adjacent months without gaps', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.month,
        DateTime(2026, 3, 17),
      );

      expect(geometry.pages, hasLength(3));
      expect(geometry.currentPage.label, 'March 2026');
      expect(geometry.pages[0].end, geometry.currentPage.start);
      expect(geometry.pages[2].start, geometry.currentPage.end);
      expect(
        geometry.currentPrimarySegments.single.start,
        geometry.currentPage.start,
      );
      expect(
        geometry.secondarySegments
            .where(
              (segment) => !segment.start.isBefore(geometry.currentPage.start),
            )
            .skip(24)
            .take(4)
            .map((segment) => segment.label),
        ['25', '26', '27', '28'],
      );
    });

    test('year mode keeps buffered month segments around the current year', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.year,
        DateTime(2026, 3, 17),
      );

      expect(geometry.pages, hasLength(3));
      expect(geometry.currentPage.label, '2026');
      expect(geometry.primarySegments[14].label, 'March 2026');
      expect(
        geometry.currentPrimarySegments.first.start,
        geometry.currentPage.start,
      );
      expect(geometry.currentPrimarySegments[2].label, 'March 2026');
      expect(
        geometry.secondarySegments
            .where(
              (segment) =>
                  segment.start.year == 2026 && segment.start.month == 3,
            )
            .map((segment) => segment.label),
        ['2', '9', '16', '23'],
      );
    });

    test('month mode keeps December to January boundaries contiguous', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.month,
        DateTime(2026, 1, 15),
      );

      expect(geometry.pages[0].start, DateTime(2025, 12));
      expect(geometry.currentPage.start, DateTime(2026, 1));
      expect(geometry.pages[2].end, DateTime(2026, 2 + 1));
    });

    test('fromPages keeps cached range when current page moves inside it', () {
      final pages = <TimelinePage>[
        TimelineGeometry.pageFor(CalendarViewMode.day, DateTime(2026, 3, 23)),
        TimelineGeometry.pageFor(CalendarViewMode.day, DateTime(2026, 3, 24)),
        TimelineGeometry.pageFor(CalendarViewMode.day, DateTime(2026, 3, 25)),
        TimelineGeometry.pageFor(CalendarViewMode.day, DateTime(2026, 3, 26)),
      ];

      final geometry = TimelineGeometry.fromPages(
        CalendarViewMode.day,
        pages,
        2,
      );

      expect(geometry.start, DateTime(2026, 3, 23));
      expect(geometry.end, DateTime(2026, 3, 27));
      expect(geometry.currentPage.start, DateTime(2026, 3, 25));
      expect(
        geometry.currentPrimarySegments.single.start,
        DateTime(2026, 3, 25),
      );
    });

    test('month mode snaps movement to two hours', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.month,
        DateTime(2026, 3, 17),
      );

      expect(
        geometry.snap(DateTime(2026, 3, 17, 8, 59)),
        DateTime(2026, 3, 17, 8),
      );
      expect(
        geometry.snap(DateTime(2026, 3, 17, 9, 1)),
        DateTime(2026, 3, 17, 10),
      );
    });

    test('year mode snaps movement to one day', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.year,
        DateTime(2026, 3, 17),
      );

      expect(
        geometry.snap(DateTime(2026, 3, 10, 11, 59)),
        DateTime(2026, 3, 10),
      );
      expect(
        geometry.snap(DateTime(2026, 3, 10, 12, 1)),
        DateTime(2026, 3, 11),
      );
    });

    test('week segment starts at week scale and eases toward month', () {
      expect(
        timelinePixelsPerMinuteForZoomLevel(1.6),
        timelinePixelsPerMinuteForMode(CalendarViewMode.week),
      );
      expect(
        timelinePixelsPerMinuteForZoomLevel(2.0),
        closeTo(
          timelinePixelsPerMinuteForMode(CalendarViewMode.week) +
              (timelinePixelsPerMinuteForMode(CalendarViewMode.month) -
                      timelinePixelsPerMinuteForMode(CalendarViewMode.week)) /
                  2,
          1e-9,
        ),
      );
      expect(
        timelinePixelsPerMinuteForZoomLevel(2.4),
        closeTo(timelinePixelsPerMinuteForMode(CalendarViewMode.month), 1e-9),
      );
    });

    test('year segment keeps zooming out after year starts', () {
      final yearScale = timelinePixelsPerMinuteForMode(CalendarViewMode.year);

      expect(
        timelinePixelsPerMinuteForZoomLevel(3.2),
        closeTo(yearScale, 1e-9),
      );
      expect(timelinePixelsPerMinuteForZoomLevel(3.6), lessThan(yearScale));
      expect(
        timelinePixelsPerMinuteForZoomLevel(4.0),
        lessThan(timelinePixelsPerMinuteForZoomLevel(3.6)),
      );
    });
  });
}
