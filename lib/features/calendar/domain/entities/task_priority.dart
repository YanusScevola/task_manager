import 'package:flutter/material.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';

enum TaskPriority {
  low('Low', AppTheme.textSecondary),
  medium('Medium', AppTheme.accentYellow),
  high('High', AppTheme.accentRed);

  const TaskPriority(this.label, this.color);

  final String label;
  final Color color;

  static TaskPriority fromName(String value) {
    return TaskPriority.values.firstWhere(
      (item) => item.name == value,
      orElse: () => TaskPriority.low,
    );
  }
}
