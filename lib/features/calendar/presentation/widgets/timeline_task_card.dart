import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_occurrence.dart';

class TimelineTaskCard extends StatefulWidget {
  const TimelineTaskCard({
    super.key,
    required this.occurrence,
    required this.axis,
    required this.onTap,
    required this.onDelete,
    required this.onMoveStart,
    required this.onMoveUpdate,
    required this.onMoveEnd,
    required this.onMoveCancel,
    required this.onResizeBegin,
    required this.onResizeStart,
    required this.onResizeEnd,
    required this.onResizeFinish,
    required this.onResizeCancel,
    this.isPreview = false,
    this.isDragging = false,
  });

  final CalendarOccurrence occurrence;
  final Axis axis;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onMoveStart;
  final ValueChanged<Offset> onMoveUpdate;
  final VoidCallback onMoveEnd;
  final VoidCallback onMoveCancel;
  final VoidCallback onResizeBegin;
  final ValueChanged<double> onResizeStart;
  final ValueChanged<double> onResizeEnd;
  final VoidCallback onResizeFinish;
  final VoidCallback onResizeCancel;
  final bool isPreview;
  final bool isDragging;

  @override
  State<TimelineTaskCard> createState() => _TimelineTaskCardState();
}

class _TimelineTaskCardState extends State<TimelineTaskCard> {
  static const _dragStartDistance = 4.0;

  int? _activePointer;
  Offset? _pointerDownPosition;
  Offset? _lastPointerPosition;
  bool _dragStarted = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.isPreview
          ? MouseCursor.defer
          : widget.isDragging
          ? SystemMouseCursors.grabbing
          : SystemMouseCursors.click,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onSecondaryTapDown: widget.isPreview
              ? null
              : (details) {
                  _showTaskMenu(context, details.globalPosition);
                },
          onLongPressStart: widget.isPreview
              ? null
              : (details) {
                  _showTaskMenu(context, details.globalPosition);
                },
          child: Container(
            decoration: BoxDecoration(
              color: widget.isDragging
                  ? AppTheme.neutralTask.withValues(alpha: 0.24)
                  : AppTheme.neutralTask,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: widget.isPreview ? AppTheme.accentBlue : AppTheme.border,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.isPreview ? null : widget.onTap,
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: widget.isPreview
                          ? null
                          : _handlePointerDown,
                      onPointerMove: widget.isPreview
                          ? null
                          : _handlePointerMove,
                      onPointerUp: widget.isPreview ? null : _handlePointerUp,
                      onPointerCancel: widget.isPreview
                          ? null
                          : _handlePointerCancel,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                        child: ClipRect(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: widget.axis == Axis.vertical
                                ? MainAxisAlignment.start
                                : MainAxisAlignment.center,
                            children: [
                              Text(
                                widget.occurrence.task.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  height: 1.2,
                                ),
                              ),
                              if (widget.occurrence.task.description.isNotEmpty)
                                if (widget.axis == Axis.vertical)
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        widget.occurrence.task.description,
                                        maxLines: null,
                                        overflow: TextOverflow.fade,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textSecondary,
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      widget.occurrence.task.description,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textSecondary,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: widget.axis == Axis.horizontal
                      ? Alignment.centerLeft
                      : Alignment.topCenter,
                  child: ResizeHandle(
                    onDragStart: widget.onResizeBegin,
                    onDrag: widget.onResizeStart,
                    onDragEnd: widget.onResizeFinish,
                    onDragCancel: widget.onResizeCancel,
                    alignment: widget.axis == Axis.horizontal
                        ? Alignment.centerLeft
                        : Alignment.topCenter,
                    axis: widget.axis,
                  ),
                ),
                Align(
                  alignment: widget.axis == Axis.horizontal
                      ? Alignment.centerRight
                      : Alignment.bottomCenter,
                  child: ResizeHandle(
                    onDragStart: widget.onResizeBegin,
                    onDrag: widget.onResizeEnd,
                    onDragEnd: widget.onResizeFinish,
                    onDragCancel: widget.onResizeCancel,
                    alignment: widget.axis == Axis.horizontal
                        ? Alignment.centerRight
                        : Alignment.bottomCenter,
                    axis: widget.axis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse ||
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    _activePointer = event.pointer;
    _pointerDownPosition = event.position;
    _lastPointerPosition = event.position;
    _dragStarted = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_activePointer != event.pointer || _lastPointerPosition == null) {
      return;
    }

    final delta = event.position - _lastPointerPosition!;
    if (!_dragStarted) {
      final totalDistance =
          (event.position - _pointerDownPosition!).distanceSquared;
      if (totalDistance < _dragStartDistance * _dragStartDistance) {
        return;
      }
      _dragStarted = true;
      widget.onMoveStart();
    }

    widget.onMoveUpdate(delta);
    _lastPointerPosition = event.position;
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (_activePointer != event.pointer) {
      return;
    }
    if (_dragStarted) {
      widget.onMoveEnd();
    }
    _resetPointerState();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_activePointer != event.pointer) {
      return;
    }
    if (_dragStarted) {
      widget.onMoveCancel();
    }
    _resetPointerState();
  }

  void _resetPointerState() {
    _activePointer = null;
    _pointerDownPosition = null;
    _lastPointerPosition = null;
    _dragStarted = false;
  }

  Future<void> _showTaskMenu(
    BuildContext context,
    Offset globalPosition,
  ) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final action = await showMenu<_TaskCardAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem<_TaskCardAction>(
          value: _TaskCardAction.edit,
          child: Text('Edit'),
        ),
        PopupMenuItem<_TaskCardAction>(
          value: _TaskCardAction.delete,
          child: Text('Delete'),
        ),
      ],
    );

    switch (action) {
      case _TaskCardAction.edit:
        widget.onTap();
      case _TaskCardAction.delete:
        widget.onDelete();
      case null:
        break;
    }
  }
}

enum _TaskCardAction { edit, delete }

class ResizeHandle extends StatefulWidget {
  const ResizeHandle({
    super.key,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
    required this.onDragCancel,
    required this.alignment,
    required this.axis,
  });

  final VoidCallback onDragStart;
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final VoidCallback onDragCancel;
  final Alignment alignment;
  final Axis axis;

  @override
  State<ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<ResizeHandle> {
  double _accumulated = 0;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.axis == Axis.horizontal
          ? SystemMouseCursors.resizeColumn
          : SystemMouseCursors.resizeRow,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: widget.axis == Axis.horizontal
            ? (_) {
                _accumulated = 0;
                widget.onDragStart();
              }
            : null,
        onHorizontalDragUpdate: widget.axis == Axis.horizontal
            ? (details) {
                _accumulated += details.delta.dx;
                widget.onDrag(_accumulated);
              }
            : null,
        onHorizontalDragEnd: widget.axis == Axis.horizontal
            ? (_) {
                widget.onDragEnd();
                _accumulated = 0;
              }
            : null,
        onHorizontalDragCancel: widget.axis == Axis.horizontal
            ? () {
                widget.onDragCancel();
                _accumulated = 0;
              }
            : null,
        onVerticalDragStart: widget.axis == Axis.vertical
            ? (_) {
                _accumulated = 0;
                widget.onDragStart();
              }
            : null,
        onVerticalDragUpdate: widget.axis == Axis.vertical
            ? (details) {
                _accumulated += details.delta.dy;
                widget.onDrag(_accumulated);
              }
            : null,
        onVerticalDragEnd: widget.axis == Axis.vertical
            ? (_) {
                widget.onDragEnd();
                _accumulated = 0;
              }
            : null,
        onVerticalDragCancel: widget.axis == Axis.vertical
            ? () {
                widget.onDragCancel();
                _accumulated = 0;
              }
            : null,
        child: SizedBox(
          width: widget.axis == Axis.horizontal ? 16 : double.infinity,
          height: widget.axis == Axis.vertical ? 16 : double.infinity,
          child: Align(
            alignment: widget.alignment,
            child: ResizeGrip(axis: widget.axis),
          ),
        ),
      ),
    );
  }
}

class ResizeGrip extends StatelessWidget {
  const ResizeGrip({super.key, required this.axis});

  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final isHorizontal = axis == Axis.horizontal;
    return Opacity(
      opacity: 0.28,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.textSecondary,
          borderRadius: BorderRadius.circular(999),
        ),
        child: SizedBox(
          width: isHorizontal ? 3 : 18,
          height: isHorizontal ? 18 : 3,
          child: Padding(
            padding: isHorizontal
                ? const EdgeInsets.symmetric(vertical: 2)
                : const EdgeInsets.symmetric(horizontal: 2),
            child: isHorizontal
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(
                      3,
                      (_) => Container(
                        width: 3,
                        height: 3,
                        decoration: const BoxDecoration(
                          color: AppTheme.textSecondary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(
                      3,
                      (_) => Container(
                        width: 3,
                        height: 3,
                        decoration: const BoxDecoration(
                          color: AppTheme.textSecondary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
