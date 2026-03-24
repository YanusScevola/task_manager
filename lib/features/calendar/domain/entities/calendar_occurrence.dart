import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';

class CalendarOccurrence {
  const CalendarOccurrence({
    required this.instanceId,
    required this.task,
    required this.start,
    required this.end,
    required this.isRecurringInstance,
  });

  final String instanceId;
  final CalendarTask task;
  final DateTime start;
  final DateTime end;
  final bool isRecurringInstance;

  Duration get duration => end.difference(start);

  CalendarOccurrence copyWith({
    String? instanceId,
    CalendarTask? task,
    DateTime? start,
    DateTime? end,
    bool? isRecurringInstance,
  }) {
    return CalendarOccurrence(
      instanceId: instanceId ?? this.instanceId,
      task: task ?? this.task,
      start: start ?? this.start,
      end: end ?? this.end,
      isRecurringInstance: isRecurringInstance ?? this.isRecurringInstance,
    );
  }
}
