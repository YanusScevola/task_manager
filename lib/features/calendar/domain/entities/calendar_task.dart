import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/recurrence_rule.dart';
import 'package:task_manager_app/features/calendar/domain/entities/task_priority.dart';

class CalendarTask {
  const CalendarTask({
    required this.id,
    required this.title,
    required this.description,
    required this.startDateTime,
    required this.endDateTime,
    required this.isAllDay,
    required this.priority,
    required this.recurrenceRule,
    required this.sourceType,
    required this.createdAt,
    required this.updatedAt,
    this.laneIndex,
    this.externalEventId,
    this.colorValue,
  });

  final String id;
  final String title;
  final String description;
  final DateTime startDateTime;
  final DateTime endDateTime;
  final bool isAllDay;
  final TaskPriority priority;
  final RecurrenceRule recurrenceRule;
  final CalendarSourceType sourceType;
  final String? externalEventId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int? laneIndex;
  final int? colorValue;

  Duration get duration => endDateTime.difference(startDateTime);

  CalendarTask copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? startDateTime,
    DateTime? endDateTime,
    bool? isAllDay,
    TaskPriority? priority,
    RecurrenceRule? recurrenceRule,
    CalendarSourceType? sourceType,
    String? externalEventId,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? laneIndex,
    int? colorValue,
  }) {
    return CalendarTask(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      startDateTime: startDateTime ?? this.startDateTime,
      endDateTime: endDateTime ?? this.endDateTime,
      isAllDay: isAllDay ?? this.isAllDay,
      priority: priority ?? this.priority,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      sourceType: sourceType ?? this.sourceType,
      externalEventId: externalEventId ?? this.externalEventId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      laneIndex: laneIndex ?? this.laneIndex,
      colorValue: colorValue ?? this.colorValue,
    );
  }
}
