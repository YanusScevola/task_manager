import 'package:task_manager_app/core/utils/date_time_extensions.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_occurrence.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/entities/recurrence_rule.dart';

class RecurrenceExpander {
  const RecurrenceExpander();

  List<CalendarOccurrence> expand(
    List<CalendarTask> tasks, {
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) {
    final result = <CalendarOccurrence>[];
    for (final task in tasks) {
      if (!task.recurrenceRule.isRepeating) {
        if (_intersects(
          task.startDateTime,
          task.endDateTime,
          rangeStart,
          rangeEnd,
        )) {
          result.add(
            CalendarOccurrence(
              instanceId: task.id,
              task: task,
              start: task.startDateTime,
              end: task.endDateTime,
              isRecurringInstance: false,
            ),
          );
        }
        continue;
      }

      final duration = task.endDateTime.difference(task.startDateTime);
      var cursor = task.startDateTime;
      var emitted = 0;
      while (cursor.isBefore(rangeEnd) || cursor.isAtSameMomentAs(rangeEnd)) {
        final currentEnd = cursor.add(duration);
        if (_intersects(cursor, currentEnd, rangeStart, rangeEnd)) {
          result.add(
            CalendarOccurrence(
              instanceId: '${task.id}-$emitted',
              task: task,
              start: cursor,
              end: currentEnd,
              isRecurringInstance: true,
            ),
          );
        }
        emitted++;
        if (task.recurrenceRule.count != null &&
            emitted >= task.recurrenceRule.count!) {
          break;
        }
        final next = _advance(cursor, task.recurrenceRule);
        if (next == cursor) {
          break;
        }
        if (task.recurrenceRule.until != null &&
            next.isAfter(task.recurrenceRule.until!)) {
          break;
        }
        cursor = next;
      }
    }

    result.sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  DateTime _advance(DateTime value, RecurrenceRule rule) {
    switch (rule.frequency) {
      case RecurrenceFrequency.none:
        return value;
      case RecurrenceFrequency.hourly:
        return value.add(Duration(hours: rule.interval));
      case RecurrenceFrequency.daily:
        return value.add(Duration(days: rule.interval));
      case RecurrenceFrequency.weekly:
        return value.add(Duration(days: 7 * rule.interval));
      case RecurrenceFrequency.monthly:
        return value.addMonths(rule.interval);
      case RecurrenceFrequency.yearly:
        return value.addYears(rule.interval);
    }
  }

  bool _intersects(
    DateTime start,
    DateTime end,
    DateTime rangeStart,
    DateTime rangeEnd,
  ) {
    return start.isBefore(rangeEnd) && end.isAfter(rangeStart);
  }
}
