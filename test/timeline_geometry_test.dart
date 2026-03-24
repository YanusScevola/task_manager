import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

void main() {
  group('TimelineGeometry header segments', () {
    test('hours mode shows full date and 15-minute labels', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.hours,
        DateTime(2026, 3, 17, 13, 0),
      );

      expect(geometry.primarySegments.first.label, 'March 17, 2026');
      expect(
        geometry.secondarySegments.take(4).map((segment) => segment.label),
        ['11:00', '11:15', '11:30', '11:45'],
      );
    });

    test('day mode shows full date and hourly labels', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.day,
        DateTime(2026, 3, 17, 13, 0),
      );

      expect(geometry.primarySegments.single.label, 'March 17, 2026');
      expect(
        geometry.secondarySegments.take(4).map((segment) => segment.label),
        ['00:00', '01:00', '02:00', '03:00'],
      );
    });

    test('week mode shows month-year and day numbers', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.week,
        DateTime(2026, 3, 27),
      );

      expect(geometry.primarySegments.first.label, 'March 2026');
      expect(
        geometry.secondarySegments.take(4).map((segment) => segment.label),
        ['23', '24', '25', '26'],
      );
    });

    test('month mode shows month-year and daily numbers', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.month,
        DateTime(2026, 3, 17),
      );

      expect(geometry.primarySegments.single.label, 'March 2026');
      expect(
        geometry.secondarySegments
            .skip(24)
            .take(4)
            .map((segment) => segment.label),
        ['25', '26', '27', '28'],
      );
    });

    test('year mode shows month-year and weekly day numbers', () {
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.year,
        DateTime(2026, 3, 17),
      );

      expect(geometry.primarySegments[2].label, 'March 2026');
      expect(
        geometry.secondarySegments
            .where((segment) => segment.start.month == 3)
            .map((segment) => segment.label),
        ['2', '9', '16', '23'],
      );
    });
  });
}
