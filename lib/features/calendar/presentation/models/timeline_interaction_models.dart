import 'dart:math' as math;

import 'package:task_manager_app/features/calendar/domain/entities/calendar_occurrence.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

class OccupiedTaskLane {
  const OccupiedTaskLane({
    required this.lane,
    required this.start,
    required this.end,
    this.taskTitle,
    this.instanceId,
  });

  final int lane;
  final DateTime start;
  final DateTime end;
  final String? taskTitle;
  final String? instanceId;
}

class ResolvedTaskDropCandidate {
  const ResolvedTaskDropCandidate({
    required this.lane,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.start,
    required this.end,
    required this.isValid,
    this.invalidReason,
  });

  final int lane;
  final double left;
  final double top;
  final double width;
  final double height;
  final DateTime start;
  final DateTime end;
  final bool isValid;
  final String? invalidReason;
}

ResolvedTaskDropCandidate resolveTaskDropCandidate({
  required CalendarOccurrence occurrence,
  required double previewLeft,
  required double previewTop,
  required double width,
  required double horizontalScale,
  required TimelineGeometry geometry,
  required double timelineWidth,
  required double topInset,
  required double rowHeight,
  required double rowGap,
  required List<OccupiedTaskLane> occupiedLanes,
}) {
  final maxLeft = math.max(0.0, timelineWidth - width);
  final left = previewLeft.clamp(0.0, maxLeft).toDouble();
  final laneExtent = rowHeight + rowGap;
  final hoveredLane = math.max(
    0,
    ((previewTop - topInset + rowHeight / 2) / laneExtent).floor(),
  );
  final candidateTop = topInset + hoveredLane * laneExtent;
  final candidateStart = geometry.snap(
    geometry.dateTimeForOffset(left / horizontalScale),
  );
  final candidateEnd = candidateStart.add(occurrence.duration);
  OccupiedTaskLane? collision;
  final overlaps = occupiedLanes.any((item) {
    if (item.lane != hoveredLane) {
      return false;
    }
    final overlapped =
        candidateStart.isBefore(item.end) && candidateEnd.isAfter(item.start);
    if (overlapped) {
      collision = item;
    }
    return overlapped;
  });
  final intersectsLoadedRange =
      candidateEnd.isAfter(geometry.start) &&
      candidateStart.isBefore(geometry.end);
  final invalidReason = !intersectsLoadedRange
      ? 'out-of-range visible=${geometry.start}..${geometry.end}'
      : overlaps
      ? 'overlap lane=$hoveredLane '
            'with="${collision?.taskTitle ?? 'unknown'}" '
            'instance=${collision?.instanceId ?? 'unknown'} '
            'range=${collision?.start} -> ${collision?.end}'
      : null;

  return ResolvedTaskDropCandidate(
    lane: hoveredLane,
    left: geometry.positionOf(candidateStart) * horizontalScale,
    top: candidateTop,
    width: width,
    height: rowHeight,
    start: candidateStart,
    end: candidateEnd,
    isValid: intersectsLoadedRange && !overlaps,
    invalidReason: invalidReason,
  );
}

ResolvedTaskDropCandidate resolveVerticalTaskDropCandidate({
  required CalendarOccurrence occurrence,
  required double previewLeft,
  required double previewTop,
  required double width,
  required double height,
  required double verticalScale,
  required TimelineGeometry geometry,
  required double timelineHeight,
  required double laneWidth,
  required double laneGap,
  required double laneInset,
  required List<OccupiedTaskLane> occupiedLanes,
}) {
  final laneExtent = laneWidth + laneGap;
  final hoveredLane = math.max(
    0,
    ((previewLeft - laneInset + laneWidth / 2) / laneExtent).floor(),
  );
  final candidateLeft = laneInset + hoveredLane * laneExtent;
  final maxTop = math.max(0.0, timelineHeight - height);
  final top = previewTop.clamp(0.0, maxTop).toDouble();
  final candidateStart = geometry.snap(
    geometry.dateTimeForOffset(top / verticalScale),
  );
  final candidateEnd = candidateStart.add(occurrence.duration);
  OccupiedTaskLane? collision;
  final overlaps = occupiedLanes.any((item) {
    if (item.lane != hoveredLane) {
      return false;
    }
    final overlapped =
        candidateStart.isBefore(item.end) && candidateEnd.isAfter(item.start);
    if (overlapped) {
      collision = item;
    }
    return overlapped;
  });
  final intersectsLoadedRange =
      candidateEnd.isAfter(geometry.start) &&
      candidateStart.isBefore(geometry.end);
  final invalidReason = !intersectsLoadedRange
      ? 'out-of-range visible=${geometry.start}..${geometry.end}'
      : overlaps
      ? 'overlap lane=$hoveredLane '
            'with="${collision?.taskTitle ?? 'unknown'}" '
            'instance=${collision?.instanceId ?? 'unknown'} '
            'range=${collision?.start} -> ${collision?.end}'
      : null;

  return ResolvedTaskDropCandidate(
    lane: hoveredLane,
    left: candidateLeft,
    top: geometry.positionOf(candidateStart) * verticalScale,
    width: width,
    height: height,
    start: candidateStart,
    end: candidateEnd,
    isValid: intersectsLoadedRange && !overlaps,
    invalidReason: invalidReason,
  );
}

class PositionedOccurrence {
  const PositionedOccurrence({
    required this.occurrence,
    required this.lane,
    required this.left,
    required this.width,
  });

  final CalendarOccurrence occurrence;
  final int lane;
  final double left;
  final double width;

  PositionedOccurrence copyWith({
    CalendarOccurrence? occurrence,
    int? lane,
    double? left,
    double? width,
  }) {
    return PositionedOccurrence(
      occurrence: occurrence ?? this.occurrence,
      lane: lane ?? this.lane,
      left: left ?? this.left,
      width: width ?? this.width,
    );
  }
}

class TaskDragSession {
  const TaskDragSession({
    required this.occurrence,
    required this.width,
    required this.height,
    required this.originLeft,
    required this.originTop,
    required this.previewLeft,
    required this.previewTop,
  });

  final CalendarOccurrence occurrence;
  final double width;
  final double height;
  final double originLeft;
  final double originTop;
  final double previewLeft;
  final double previewTop;

  TaskDragSession copyWith({double? previewLeft, double? previewTop}) {
    return TaskDragSession(
      occurrence: occurrence,
      width: width,
      height: height,
      originLeft: originLeft,
      originTop: originTop,
      previewLeft: previewLeft ?? this.previewLeft,
      previewTop: previewTop ?? this.previewTop,
    );
  }
}

class TaskDropCandidate {
  const TaskDropCandidate({
    required this.lane,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.start,
    required this.end,
    required this.isValid,
    this.invalidReason,
  });

  final int lane;
  final double left;
  final double top;
  final double width;
  final double height;
  final DateTime start;
  final DateTime end;
  final bool isValid;
  final String? invalidReason;
}
