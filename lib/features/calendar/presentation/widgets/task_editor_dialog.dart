import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/entities/recurrence_rule.dart';
import 'package:task_manager_app/features/calendar/domain/entities/task_priority.dart';

enum TaskEditorIntent { save, delete }

class TaskEditorResult {
  const TaskEditorResult({required this.intent, this.task});

  final TaskEditorIntent intent;
  final CalendarTask? task;
}

Future<TaskEditorResult?> showTaskEditorDialog(
  BuildContext context, {
  required DateTime start,
  required DateTime end,
  CalendarTask? existingTask,
}) {
  return showDialog<TaskEditorResult>(
    context: context,
    builder: (context) {
      return TaskEditorDialog(
        start: start,
        end: end,
        existingTask: existingTask,
      );
    },
  );
}

class TaskEditorDialog extends StatefulWidget {
  const TaskEditorDialog({
    super.key,
    required this.start,
    required this.end,
    this.existingTask,
  });

  final DateTime start;
  final DateTime end;
  final CalendarTask? existingTask;

  @override
  State<TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<TaskEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _durationController;
  late DateTime _start;
  late DateTime _end;
  late bool _isAllDay;
  late TaskPriority _priority;
  late RecurrenceFrequency _recurrence;

  @override
  void initState() {
    super.initState();
    final task = widget.existingTask;
    _start = task?.startDateTime ?? widget.start;
    _end = task?.endDateTime ?? widget.end;
    _isAllDay = task?.isAllDay ?? false;
    _priority = task?.priority ?? TaskPriority.low;
    _recurrence = task?.recurrenceRule.frequency ?? RecurrenceFrequency.none;
    _titleController = TextEditingController(text: task?.title ?? '');
    _descriptionController = TextEditingController(
      text: task?.description ?? '',
    );
    _durationController = TextEditingController(
      text: _end.difference(_start).inMinutes.toString(),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timeFormatter = DateFormat('HH:mm');
    final dateFormatter = DateFormat('MMM d, y');

    return AlertDialog(
      insetPadding: const EdgeInsets.all(24),
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.existingTask == null ? 'Create task' : 'Edit task',
            ),
          ),
          if (widget.existingTask != null)
            IconButton(
              tooltip: 'Delete task',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              color: AppTheme.accentRed,
            ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: _descriptionController,
                minLines: 3,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              SwitchListTile.adaptive(
                value: _isAllDay,
                onChanged: (value) {
                  setState(() {
                    _isAllDay = value;
                    if (value) {
                      _start = DateTime(_start.year, _start.month, _start.day);
                      _end = DateTime(_end.year, _end.month, _end.day + 1);
                      _syncDuration();
                    }
                  });
                },
                dense: true,
                activeColor: AppTheme.accentBlue,
                title: const Text('All day'),
                contentPadding: EdgeInsets.zero,
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: _PickerField(
                      label: 'Start date',
                      value: dateFormatter.format(_start),
                      onTap: () => _pickDate(isStart: true),
                    ),
                  ),
                  if (!_isAllDay)
                    Expanded(
                      child: _PickerField(
                        label: 'Start time',
                        value: timeFormatter.format(_start),
                        onTap: () => _pickTime(isStart: true),
                      ),
                    ),
                ],
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: _PickerField(
                      label: 'End date',
                      value: dateFormatter.format(_end),
                      onTap: () => _pickDate(isStart: false),
                    ),
                  ),
                  if (!_isAllDay)
                    Expanded(
                      child: _PickerField(
                        label: 'End time',
                        value: timeFormatter.format(_end),
                        onTap: () => _pickTime(isStart: false),
                      ),
                    ),
                ],
              ),
              TextField(
                controller: _durationController,
                decoration: const InputDecoration(
                  labelText: 'Duration (minutes)',
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  final minutes = int.tryParse(value);
                  if (minutes != null && minutes > 0) {
                    setState(() {
                      _end = _start.add(Duration(minutes: minutes));
                    });
                  }
                },
              ),
              DropdownButtonFormField<TaskPriority>(
                value: _priority,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: TaskPriority.values
                    .map(
                      (priority) => DropdownMenuItem(
                        value: priority,
                        child: Text(priority.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _priority = value);
                  }
                },
              ),
              DropdownButtonFormField<RecurrenceFrequency>(
                value: _recurrence,
                decoration: const InputDecoration(labelText: 'Repeat'),
                items: RecurrenceFrequency.values
                    .map(
                      (frequency) => DropdownMenuItem(
                        value: frequency,
                        child: Text(frequency.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _recurrence = value);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      final current = isStart ? _start : _end;
      final next = DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      );
      if (isStart) {
        _start = next;
        if (_end.isBefore(_start)) {
          _end = _start.add(const Duration(hours: 1));
        }
      } else {
        _end = next;
        if (_end.isBefore(_start)) {
          _end = _start.add(const Duration(hours: 1));
        }
      }
      _syncDuration();
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      final next = DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
      if (isStart) {
        _start = next;
        if (_end.isBefore(_start)) {
          _end = _start.add(const Duration(hours: 1));
        }
      } else {
        _end = next;
        if (_end.isBefore(_start)) {
          _end = _start.add(const Duration(hours: 1));
        }
      }
      _syncDuration();
    });
  }

  void _syncDuration() {
    _durationController.text = _end.difference(_start).inMinutes.toString();
  }

  Future<void> _delete() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete task?'),
          content: const Text(
            'This task will be removed from the calendar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accentRed,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete == true && mounted) {
      Navigator.of(
        context,
      ).pop(const TaskEditorResult(intent: TaskEditorIntent.delete));
    }
  }

  void _save() {
    if (_titleController.text.trim().isEmpty) {
      return;
    }
    final existingTask = widget.existingTask;
    final now = DateTime.now();
    final task =
        (existingTask ??
                CalendarTask(
                  id: now.microsecondsSinceEpoch.toString(),
                  title: '',
                  description: '',
                  startDateTime: _start,
                  endDateTime: _end,
                  isAllDay: _isAllDay,
                  priority: _priority,
                  recurrenceRule: RecurrenceRule.none,
                  sourceType:
                      existingTask?.sourceType ?? CalendarSourceType.local,
                  createdAt: now,
                  updatedAt: now,
                ))
            .copyWith(
              title: _titleController.text.trim(),
              description: _descriptionController.text.trim(),
              startDateTime: _start,
              endDateTime: _end,
              isAllDay: _isAllDay,
              priority: _priority,
              recurrenceRule: RecurrenceRule(
                frequency: _recurrence,
                interval: 1,
                timezone: DateTime.now().timeZoneName,
              ),
              updatedAt: now,
            );

    Navigator.of(
      context,
    ).pop(TaskEditorResult(intent: TaskEditorIntent.save, task: task));
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.panelMuted,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
            ),
            Text(value),
          ],
        ),
      ),
    );
  }
}
