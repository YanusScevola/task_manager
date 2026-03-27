import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';

class CalendarViewportState {
  const CalendarViewportState({
    required this.viewMode,
    required this.anchorDate,
    this.zoomLevel = 2,
    this.horizontalOffset = 0,
    this.verticalOffset = 0,
  });

  final CalendarViewMode viewMode;
  final DateTime anchorDate;
  final double zoomLevel;
  final double horizontalOffset;
  final double verticalOffset;

  CalendarViewportState copyWith({
    CalendarViewMode? viewMode,
    DateTime? anchorDate,
    double? zoomLevel,
    double? horizontalOffset,
    double? verticalOffset,
  }) {
    return CalendarViewportState(
      viewMode: viewMode ?? this.viewMode,
      anchorDate: anchorDate ?? this.anchorDate,
      zoomLevel: zoomLevel ?? this.zoomLevel,
      horizontalOffset: horizontalOffset ?? this.horizontalOffset,
      verticalOffset: verticalOffset ?? this.verticalOffset,
    );
  }
}
