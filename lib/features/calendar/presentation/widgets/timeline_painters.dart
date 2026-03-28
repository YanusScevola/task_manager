import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

const _headerPrimaryRowHeight = 32.0;
const _headerSecondaryRowHeight = 46.0;
const _headerPrimaryLabelLeftPadding = 8.0;

class HeaderPainter extends CustomPainter {
  const HeaderPainter({
    required this.geometry,
    required this.now,
    this.horizontalScale = 1,
  });

  final TimelineGeometry geometry;
  final double horizontalScale;
  final DateTime now;

  @override
  void paint(Canvas canvas, Size size) {
    final primaryPaint = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 2;
    final secondaryPaint = Paint()
      ..color = AppTheme.grid
      ..strokeWidth = 1;
    final secondaryText = TextPainter(textDirection: TextDirection.ltr);

    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.panel);

    final primaryDays = {
      for (final s in geometry.primarySegments)
        DateTime(s.start.year, s.start.month, s.start.day),
    };

    for (final segment in geometry.secondarySegments) {
      final segDay = DateTime(
        segment.start.year,
        segment.start.month,
        segment.start.day,
      );
      final isPrimaryDay = primaryDays.contains(segDay);
      final dx = geometry.positionOf(segment.start) * horizontalScale;
      if (!isPrimaryDay) {
        canvas.drawLine(
          Offset(dx, _headerPrimaryRowHeight),
          Offset(dx, size.height),
          secondaryPaint,
        );
      }
      secondaryText.text = TextSpan(
        text: segment.label,
        style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
      );
      secondaryText.layout(maxWidth: 72);
      final secondaryTextTop =
          _headerPrimaryRowHeight +
          ((_headerSecondaryRowHeight - secondaryText.height) / 2);
      secondaryText.paint(canvas, Offset(dx + 6, secondaryTextTop));
    }

    canvas.drawLine(
      Offset(0, _headerPrimaryRowHeight),
      Offset(size.width, _headerPrimaryRowHeight),
      primaryPaint,
    );

    for (final segment in geometry.primarySegments) {
      final dx = geometry.positionOf(segment.start) * horizontalScale;
      canvas.drawLine(
        Offset(dx, _headerPrimaryRowHeight),
        Offset(dx, size.height),
        primaryPaint,
      );
    }

    if (now.isAfter(geometry.start) && now.isBefore(geometry.end)) {
      final nowDx = geometry.positionOf(now) * horizontalScale;
      canvas.drawLine(
        Offset(nowDx, 0),
        Offset(nowDx, size.height),
        Paint()
          ..color = AppTheme.accentRed
          ..strokeWidth = 1,
      );
      canvas.drawCircle(
        Offset(nowDx, 32),
        4,
        Paint()..color = AppTheme.accentRed,
      );
    }
  }

  @override
  bool shouldRepaint(covariant HeaderPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.horizontalScale != horizontalScale ||
        oldDelegate.now != now;
  }
}

class StickyPrimaryHeaderRow extends StatelessWidget {
  const StickyPrimaryHeaderRow({
    super.key,
    required this.geometry,
    required this.horizontalScale,
    required this.scrollController,
    required this.viewportWidth,
  });

  final TimelineGeometry geometry;
  final double horizontalScale;
  final ScrollController scrollController;
  final double viewportWidth;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: scrollController,
        builder: (context, child) {
          final scrollOffset = scrollController.positions.isNotEmpty
              ? scrollController.positions.last.pixels
              : 0.0;
          final layouts = stickyPrimaryHeaderLayouts(
            geometry: geometry,
            horizontalScale: horizontalScale,
            scrollOffset: scrollOffset,
            viewportWidth: viewportWidth,
          );
          return Stack(
            children: [
              for (final layout in layouts)
                Positioned(
                  left: layout.left,
                  top: 0,
                  width: layout.width,
                  height: _headerPrimaryRowHeight,
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: _headerPrimaryLabelLeftPadding,
                        ),
                        child: Text(
                          layout.label,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class StickyPrimaryHeaderSegmentLayout {
  const StickyPrimaryHeaderSegmentLayout({
    required this.label,
    required this.left,
    required this.width,
  });

  final String label;
  final double left;
  final double width;
}

List<StickyPrimaryHeaderSegmentLayout> stickyPrimaryHeaderLayouts({
  required TimelineGeometry geometry,
  required double horizontalScale,
  required double scrollOffset,
  required double viewportWidth,
}) {
  if (viewportWidth <= 0 || geometry.primarySegments.isEmpty) {
    return const [];
  }

  var activeSegmentIndex = 0;
  for (var index = 0; index < geometry.primarySegments.length; index++) {
    final segment = geometry.primarySegments[index];
    final segmentStart = geometry.positionOf(segment.start) * horizontalScale;
    if (segmentStart <= scrollOffset) {
      activeSegmentIndex = index;
      continue;
    }
    break;
  }

  final layouts = <StickyPrimaryHeaderSegmentLayout>[];

  void addLayout({
    required HeaderSegment segment,
    required double left,
    required double width,
  }) {
    if (width <= 0) {
      return;
    }
    layouts.add(
      StickyPrimaryHeaderSegmentLayout(
        label: segment.label,
        left: left,
        width: width,
      ),
    );
  }

  final activeSegment = geometry.primarySegments[activeSegmentIndex];
  final activeSegmentEnd =
      geometry.positionOf(activeSegment.end) * horizontalScale;
  addLayout(
    segment: activeSegment,
    left: 0,
    width: math.min(viewportWidth, activeSegmentEnd - scrollOffset),
  );

  for (
    var index = activeSegmentIndex + 1;
    index < geometry.primarySegments.length;
    index++
  ) {
    final segment = geometry.primarySegments[index];
    final left =
        geometry.positionOf(segment.start) * horizontalScale - scrollOffset;
    if (left >= viewportWidth) {
      break;
    }
    final right = math.min(
      viewportWidth,
      geometry.positionOf(segment.end) * horizontalScale - scrollOffset,
    );
    addLayout(segment: segment, left: left, width: right - left);
  }

  return layouts;
}

class TimelineGridPainter extends CustomPainter {
  const TimelineGridPainter({
    required this.geometry,
    required this.laneCount,
    required this.topInset,
    required this.rowHeight,
    required this.rowGap,
    this.horizontalScale = 1,
  });

  final TimelineGeometry geometry;
  final int laneCount;
  final double topInset;
  final double rowHeight;
  final double rowGap;
  final double horizontalScale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.panel);

    final primaryPaint = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 2;
    final secondaryPaint = Paint()
      ..color = AppTheme.grid
      ..strokeWidth = 1;
    final lanePaint = Paint()
      ..color = AppTheme.panelMuted
      ..style = PaintingStyle.fill;

    for (var lane = 0; lane < laneCount; lane++) {
      final top = topInset + lane * (rowHeight + rowGap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, top, size.width, rowHeight),
          const Radius.circular(18),
        ),
        lanePaint,
      );
    }

    final primaryDays = {
      for (final s in geometry.primarySegments)
        DateTime(s.start.year, s.start.month, s.start.day),
    };

    for (final segment in geometry.secondarySegments) {
      final segDay = DateTime(
        segment.start.year,
        segment.start.month,
        segment.start.day,
      );
      if (primaryDays.contains(segDay)) continue;
      final dx = geometry.positionOf(segment.start) * horizontalScale;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), secondaryPaint);
    }

    for (final segment in geometry.primarySegments) {
      final dx = geometry.positionOf(segment.start) * horizontalScale;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), primaryPaint);
    }
  }

  @override
  bool shouldRepaint(covariant TimelineGridPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.laneCount != laneCount ||
        oldDelegate.topInset != topInset ||
        oldDelegate.rowHeight != rowHeight ||
        oldDelegate.rowGap != rowGap ||
        oldDelegate.horizontalScale != horizontalScale;
  }
}

class VerticalHeaderPainter extends CustomPainter {
  const VerticalHeaderPainter({
    required this.geometry,
    required this.verticalScale,
    required this.now,
  });

  final TimelineGeometry geometry;
  final double verticalScale;
  final DateTime now;

  @override
  void paint(Canvas canvas, Size size) {
    final primaryPaint = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 2;
    final secondaryPaint = Paint()
      ..color = AppTheme.grid
      ..strokeWidth = 1;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.panel);

    final primaryDays = {
      for (final s in geometry.primarySegments)
        DateTime(s.start.year, s.start.month, s.start.day),
    };

    for (final segment in geometry.secondarySegments) {
      final segDay = DateTime(
        segment.start.year,
        segment.start.month,
        segment.start.day,
      );
      if (primaryDays.contains(segDay)) continue;
      final dy = geometry.positionOf(segment.start) * verticalScale;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), secondaryPaint);
      textPainter.text = TextSpan(
        text: segment.label,
        style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
      );
      textPainter.layout(maxWidth: size.width - 20);
      textPainter.paint(canvas, Offset(10, dy + 6));
    }

    for (final segment in geometry.primarySegments) {
      final dy = geometry.positionOf(segment.start) * verticalScale;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), primaryPaint);
      textPainter.text = TextSpan(
        text: segment.label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
      );
      textPainter.layout(maxWidth: size.width - 20);
      textPainter.paint(canvas, Offset(10, dy + 14));
    }

    if (now.isAfter(geometry.start) && now.isBefore(geometry.end)) {
      final nowDy = geometry.positionOf(now) * verticalScale;
      canvas.drawLine(
        Offset(0, nowDy),
        Offset(size.width, nowDy),
        Paint()
          ..color = AppTheme.accentRed
          ..strokeWidth = 1,
      );
      canvas.drawCircle(
        Offset(size.width - 8, nowDy),
        4,
        Paint()..color = AppTheme.accentRed,
      );
    }
  }

  @override
  bool shouldRepaint(covariant VerticalHeaderPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.verticalScale != verticalScale ||
        oldDelegate.now != now;
  }
}

class VerticalTimelineGridPainter extends CustomPainter {
  const VerticalTimelineGridPainter({
    required this.geometry,
    required this.laneCount,
    required this.verticalScale,
    required this.laneWidth,
    required this.laneGap,
    required this.laneInset,
  });

  final TimelineGeometry geometry;
  final int laneCount;
  final double verticalScale;
  final double laneWidth;
  final double laneGap;
  final double laneInset;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.panel);

    final primaryPaint = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 2;
    final secondaryPaint = Paint()
      ..color = AppTheme.grid
      ..strokeWidth = 1;
    final lanePaint = Paint()
      ..color = AppTheme.panelMuted
      ..style = PaintingStyle.fill;

    for (var lane = 0; lane < laneCount; lane++) {
      final left = laneInset + lane * (laneWidth + laneGap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 0, laneWidth, size.height),
          const Radius.circular(18),
        ),
        lanePaint,
      );
    }

    final primaryDays = {
      for (final s in geometry.primarySegments)
        DateTime(s.start.year, s.start.month, s.start.day),
    };

    for (final segment in geometry.secondarySegments) {
      final segDay = DateTime(
        segment.start.year,
        segment.start.month,
        segment.start.day,
      );
      if (primaryDays.contains(segDay)) continue;
      final dy = geometry.positionOf(segment.start) * verticalScale;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), secondaryPaint);
    }

    for (final segment in geometry.primarySegments) {
      final dy = geometry.positionOf(segment.start) * verticalScale;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), primaryPaint);
    }
  }

  @override
  bool shouldRepaint(covariant VerticalTimelineGridPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.laneCount != laneCount ||
        oldDelegate.verticalScale != verticalScale ||
        oldDelegate.laneWidth != laneWidth ||
        oldDelegate.laneGap != laneGap ||
        oldDelegate.laneInset != laneInset;
  }
}
