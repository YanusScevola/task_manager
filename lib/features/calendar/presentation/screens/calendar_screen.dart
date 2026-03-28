import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';
import 'package:task_manager_app/features/calendar/data/repositories/calendar_repository_impl.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_occurrence.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_timeline_orientation.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_repository.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';
import 'package:task_manager_app/features/calendar/presentation/models/timeline_interaction_models.dart';
import 'package:task_manager_app/features/calendar/presentation/models/timeline_resize_utils.dart';
import 'package:task_manager_app/features/calendar/presentation/controllers/calendar_controller.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/calendar_top_bar.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/sync_sources_sheet.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/task_editor_dialog.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/timeline_painters.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/timeline_task_card.dart';

const _paginationEdgeTolerance = 0.5;
const _paginationPrefetchDistance = 100.0;
const _verticalHeaderWidth = 124.0;
const _verticalLaneWidth = 280.0;
const _verticalLaneGap = 12.0;
const _verticalLaneInset = 12.0;

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  static const _headerHeight = 78.0;
  static const _rowHeight = 66.0;
  static const _rowGap = 12.0;
  static const _headerScrollKey = Key('calendar_header_horizontal_scroll');
  static const _bodyHorizontalScrollKey = Key(
    'calendar_body_horizontal_scroll',
  );
  static const _bodyVerticalScrollKey = Key('calendar_body_vertical_scroll');

  late final ScrollController _headerScrollController;
  late final ScrollController _bodyHorizontalController;
  late final ScrollController _bodyVerticalController;
  bool _syncingHorizontal = false;
  bool _hydratedOffsets = false;
  bool _initialViewportApplied = false;
  bool _suppressScrollHandlers = false;
  TimelineGeometry? _latestGeometry;
  DateTime _now = DateTime.now();
  Timer? _nowTimer;
  CalendarOccurrence? _activeResizeOccurrence;
  CalendarOccurrence? _activeResizePreviewOccurrence;
  TaskDragSession? _activeTaskDrag;
  TaskDropCandidate? _activeTaskDropCandidate;
  TaskDropCandidate? _activeCreatePreview;
  final Map<String, int> _resolvedLanesByInstance = {};
  List<PositionedOccurrence> _latestVisiblePositioned = const [];
  double _timelineViewportWidth = 0;

  bool get _isVerticalTimeline =>
      ref.read(calendarControllerProvider).viewport.timelineOrientation ==
      CalendarTimelineOrientation.vertical;

  @override
  void initState() {
    super.initState();
    _headerScrollController = ScrollController();
    _bodyHorizontalController = ScrollController();
    _bodyVerticalController = ScrollController();
    _headerScrollController.addListener(_syncHeaderToBody);
    _bodyHorizontalController.addListener(_syncBodyToHeader);
    _bodyVerticalController.addListener(_handleVerticalScroll);
    _nowTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _headerScrollController
      ..removeListener(_syncHeaderToBody)
      ..dispose();
    _bodyHorizontalController
      ..removeListener(_syncBodyToHeader)
      ..dispose();
    _bodyVerticalController
      ..removeListener(_handleVerticalScroll)
      ..dispose();
    _nowTimer?.cancel();
    super.dispose();
  }

  void _syncHeaderToBody() {
    final targetController = _isVerticalTimeline
        ? _bodyVerticalController
        : _bodyHorizontalController;
    if (_syncingHorizontal ||
        _suppressScrollHandlers ||
        !targetController.hasClients) {
      return;
    }
    _syncingHorizontal = true;
    targetController.jumpTo(
      _headerScrollController.offset.clamp(
        0,
        targetController.position.maxScrollExtent,
      ),
    );
    _syncingHorizontal = false;
    if (_isVerticalTimeline) {
      _persistViewportOffsets();
      _maybeRepaginate();
    } else {
      _handleHorizontalViewportChanged();
    }
  }

  void _syncBodyToHeader() {
    if (_isVerticalTimeline) {
      return;
    }
    if (_syncingHorizontal ||
        _suppressScrollHandlers ||
        !_headerScrollController.hasClients) {
      return;
    }
    _syncingHorizontal = true;
    _headerScrollController.jumpTo(
      _bodyHorizontalController.offset.clamp(
        0,
        _headerScrollController.position.maxScrollExtent,
      ),
    );
    _syncingHorizontal = false;
    _handleHorizontalViewportChanged();
  }

  void _handleVerticalScroll() {
    if (_suppressScrollHandlers) {
      return;
    }
    if (_isVerticalTimeline && _headerScrollController.hasClients) {
      _syncingHorizontal = true;
      try {
        _headerScrollController.jumpTo(
          _bodyVerticalController.offset.clamp(
            0,
            _headerScrollController.position.maxScrollExtent,
          ),
        );
      } finally {
        _syncingHorizontal = false;
      }
      _maybeRepaginate();
    }
    _persistViewportOffsets();
  }

  void _handleHorizontalViewportChanged() {
    if (_suppressScrollHandlers) {
      return;
    }
    _persistViewportOffsets();
    if (!_isVerticalTimeline) {
      _maybeRepaginate();
    }
  }

  void _persistViewportOffsets({DateTime? focusDate}) {
    final resolvedFocusDate = focusDate ?? _currentViewportFocusDate();
    ref
        .read(calendarControllerProvider.notifier)
        .updateScrollOffsets(
          focusDate: resolvedFocusDate,
          horizontalOffset: _bodyHorizontalController.hasClients
              ? _bodyHorizontalController.offset
              : null,
          verticalOffset: _bodyVerticalController.hasClients
              ? _bodyVerticalController.offset
              : null,
        );
  }

  DateTime? _currentViewportFocusDate() {
    final geometry = _latestGeometry;
    final timeAxisController = _isVerticalTimeline
        ? _bodyVerticalController
        : _bodyHorizontalController;
    if (geometry == null || !timeAxisController.hasClients) {
      return null;
    }
    final metrics = _resolveHorizontalMetrics(geometry);
    if (metrics == null || metrics.scale <= 0) {
      return null;
    }
    final viewportDimension = timeAxisController.position.viewportDimension;
    if (viewportDimension <= 0) {
      return null;
    }
    final centerOffset = timeAxisController.offset + viewportDimension / 2;
    final contentCenterOffset = (centerOffset - metrics.leading).clamp(
      0.0,
      metrics.timelineWidth,
    );
    return geometry.dateTimeForOffset(contentCenterOffset / metrics.scale);
  }

  ({double leading, double trailing}) _timelineHorizontalInsets(
    TimelineGeometry geometry,
    double horizontalScale,
  ) {
    return (leading: 0, trailing: 0);
  }

  ({double scale, double leading, double timelineWidth})?
  _resolveHorizontalMetrics(TimelineGeometry geometry) {
    if (_timelineViewportWidth <= 0) {
      return null;
    }
    final zoomLevel = ref.read(calendarControllerProvider).viewport.zoomLevel;
    final scale = _timelineHorizontalScale(
      geometry,
      _timelineViewportWidth,
      zoomLevel,
    );
    if (scale <= 0) {
      return null;
    }
    final insets = _timelineHorizontalInsets(geometry, scale);
    return (
      scale: scale,
      leading: insets.leading,
      timelineWidth: geometry.width * scale,
    );
  }

  void _maybeRepaginate() {
    final geometry = _latestGeometry;
    final timeAxisController = _isVerticalTimeline
        ? _bodyVerticalController
        : _bodyHorizontalController;
    if (geometry == null || !timeAxisController.hasClients) {
      return;
    }
    final metrics = _resolveHorizontalMetrics(geometry);
    if (metrics == null || metrics.scale <= 0) {
      return;
    }
    final position = timeAxisController.position;
    final viewportDimension = position.viewportDimension;
    if (viewportDimension <= 0) {
      return;
    }

    final currentOffset = position.pixels;
    final prefetchThreshold = math.min(
      _paginationPrefetchDistance,
      viewportDimension / 3,
    );
    final isAtLeftEdge =
        currentOffset <= prefetchThreshold + _paginationEdgeTolerance;
    final isAtRightEdge =
        currentOffset >=
        position.maxScrollExtent - prefetchThreshold - _paginationEdgeTolerance;

    if (!isAtLeftEdge && !isAtRightEdge) {
      return;
    }

    final edgeOffset = isAtLeftEdge
        ? currentOffset
        : currentOffset + viewportDimension;
    final edgeDate = geometry.dateTimeForOffset(edgeOffset / metrics.scale);
    final oldEdgePixel = geometry.positionOf(edgeDate) * metrics.scale;

    final update = ref
        .read(calendarControllerProvider.notifier)
        .ensurePageForDate(edgeDate);

    if (update.pagesChanged) {
      // timelineGeometryProvider is a synchronous Provider — Riverpod
      // recomputes it eagerly on ref.read after the state change above.
      final newGeometry = ref.read(timelineGeometryProvider);
      final newScale = _timelineHorizontalScale(
        newGeometry,
        position.viewportDimension,
        ref.read(calendarControllerProvider).viewport.zoomLevel,
      );
      final delta = newGeometry.positionOf(edgeDate) * newScale - oldEdgePixel;

      if (delta.abs() > 0.5) {
        // Apply correction SYNCHRONOUSLY — before the next build/layout phase.
        // When Flutter's layout calls BallisticScrollActivity.applyNewDimensions,
        // it restarts the simulation from position.pixels, which is already
        // corrected here, so the fling continues without interruption.
        _suppressScrollHandlers = true;
        try {
          timeAxisController.position.correctBy(delta);
          if (_headerScrollController.hasClients) {
            _headerScrollController.position.correctBy(delta);
          }
        } finally {
          _suppressScrollHandlers = false;
        }
        _persistViewportOffsets();
      }
    }
  }

  void _alignNowIndicatorToCenter({
    double? verticalOffset,
    bool persist = true,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final timeAxisController = _isVerticalTimeline
          ? _bodyVerticalController
          : _bodyHorizontalController;
      if (!mounted || !timeAxisController.hasClients) {
        return;
      }
      final geometry = ref.read(timelineGeometryProvider);
      final now = DateTime.now();
      if (now.isBefore(geometry.start) || !now.isBefore(geometry.end)) {
        _jumpToOffsets(verticalOffset: verticalOffset, persist: persist);
        return;
      }
      final horizontalScale = _timelineHorizontalScale(
        geometry,
        timeAxisController.position.viewportDimension,
        ref.read(calendarControllerProvider).viewport.zoomLevel,
      );
      final viewportDimension = timeAxisController.position.viewportDimension;
      if (viewportDimension <= 0) {
        return;
      }
      final targetOffset =
          geometry.positionOf(now) * horizontalScale - viewportDimension / 2;
      _jumpToOffsets(
        horizontalOffset: _isVerticalTimeline ? null : targetOffset,
        verticalOffset: _isVerticalTimeline ? targetOffset : verticalOffset,
        persist: persist,
      );
    });
  }

  void _handleZoomLevelChanged(double zoomLevel) {
    final geometry = _latestGeometry;
    final timeAxisController = _isVerticalTimeline
        ? _bodyVerticalController
        : _bodyHorizontalController;
    if (geometry == null || !timeAxisController.hasClients) {
      ref.read(calendarControllerProvider.notifier).setZoomLevel(zoomLevel);
      return;
    }
    final metrics = _resolveHorizontalMetrics(geometry);
    if (metrics == null || metrics.scale <= 0) {
      ref.read(calendarControllerProvider.notifier).setZoomLevel(zoomLevel);
      return;
    }
    final viewportDimension = timeAxisController.position.viewportDimension;
    if (viewportDimension <= 0) {
      ref.read(calendarControllerProvider.notifier).setZoomLevel(zoomLevel);
      return;
    }
    final centerOffset = timeAxisController.offset + viewportDimension / 2;
    final contentCenterOffset = (centerOffset - metrics.leading).clamp(
      0.0,
      metrics.timelineWidth,
    );
    final centerDate = geometry.dateTimeForOffset(
      contentCenterOffset / metrics.scale,
    );
    final currentBodyOffset = timeAxisController.offset;
    final currentHeaderOffset = _headerScrollController.hasClients
        ? _headerScrollController.offset
        : 0.0;
    if (_isVerticalTimeline) {
      debugPrint(
        '[timeline.zoom.vertical] '
        'phase=before '
        'mode=${geometry.mode.name} '
        'requested=${zoomLevel.toStringAsFixed(3)} '
        'saved=${ref.read(calendarControllerProvider).viewport.zoomLevel.toStringAsFixed(3)} '
        'center=${centerDate.toIso8601String()} '
        'bodyOffset=${currentBodyOffset.toStringAsFixed(1)} '
        'headerOffset=${currentHeaderOffset.toStringAsFixed(1)} '
        'scale=${metrics.scale.toStringAsFixed(4)} '
        'timelineWidth=${metrics.timelineWidth.toStringAsFixed(1)}',
      );
    }
    ref
        .read(calendarControllerProvider.notifier)
        .setZoomLevel(zoomLevel, focusDate: centerDate);
    final newGeometry = ref.read(timelineGeometryProvider);
    final newZoomLevel = ref
        .read(calendarControllerProvider)
        .viewport
        .zoomLevel;
    final newScale = _timelineHorizontalScale(
      newGeometry,
      viewportDimension,
      newZoomLevel,
    );
    final newInsets = _timelineHorizontalInsets(newGeometry, newScale);
    // Update cached geometry immediately so the next slider tick uses the
    // same timeline model that is already applied in controller state.
    _latestGeometry = newGeometry;
    final targetOffset =
        newInsets.leading +
        newGeometry.positionOf(centerDate) * newScale -
        viewportDimension / 2;
    if (_isVerticalTimeline) {
      debugPrint(
        '[timeline.zoom.vertical] '
        'phase=after '
        'mode=${newGeometry.mode.name} '
        'requested=${zoomLevel.toStringAsFixed(3)} '
        'saved=${newZoomLevel.toStringAsFixed(3)} '
        'center=${centerDate.toIso8601String()} '
        'targetOffset=${targetOffset.toStringAsFixed(1)} '
        'scale=${newScale.toStringAsFixed(4)} '
        'timelineWidth=${(newGeometry.width * newScale).toStringAsFixed(1)}',
      );
    }
    final delta = targetOffset - currentBodyOffset;
    if (delta.abs() > 0.5) {
      _suppressScrollHandlers = true;
      try {
        timeAxisController.position.correctBy(delta);
        if (_headerScrollController.hasClients) {
          _headerScrollController.position.correctBy(
            targetOffset - currentHeaderOffset,
          );
        }
      } finally {
        _suppressScrollHandlers = false;
      }
      _persistViewportOffsets(focusDate: centerDate);
    }
  }

  void _jumpToOffsets({
    double? horizontalOffset,
    double? verticalOffset,
    bool persist = false,
  }) {
    _suppressScrollHandlers = true;
    try {
      if (horizontalOffset != null && _bodyHorizontalController.hasClients) {
        final clamped = horizontalOffset
            .clamp(0, _bodyHorizontalController.position.maxScrollExtent)
            .toDouble();
        _bodyHorizontalController.jumpTo(clamped);
      }
      if (horizontalOffset != null &&
          _headerScrollController.hasClients &&
          !_isVerticalTimeline) {
        final clamped = horizontalOffset
            .clamp(0, _headerScrollController.position.maxScrollExtent)
            .toDouble();
        _headerScrollController.jumpTo(clamped);
      }
      if (verticalOffset != null && _bodyVerticalController.hasClients) {
        final clamped = verticalOffset
            .clamp(0, _bodyVerticalController.position.maxScrollExtent)
            .toDouble();
        _bodyVerticalController.jumpTo(clamped);
      }
      if (verticalOffset != null &&
          _headerScrollController.hasClients &&
          _isVerticalTimeline) {
        final clamped = verticalOffset
            .clamp(0, _headerScrollController.position.maxScrollExtent)
            .toDouble();
        _headerScrollController.jumpTo(clamped);
      }
    } finally {
      _suppressScrollHandlers = false;
    }
    if (persist) {
      _persistViewportOffsets();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(
      calendarControllerProvider.select((state) => state.ready),
    );
    final selectedMode = ref.watch(
      calendarControllerProvider.select((state) => state.viewport.viewMode),
    );
    final zoomLevel = ref.watch(
      calendarControllerProvider.select((state) => state.viewport.zoomLevel),
    );
    final timelineOrientation = ref.watch(
      calendarControllerProvider.select(
        (state) => state.viewport.timelineOrientation,
      ),
    );
    final syncInProgress = ref.watch(
      calendarControllerProvider.select((state) => state.syncInProgress),
    );
    final geometry = ref.watch(timelineGeometryProvider);
    final occurrencesValue = ref.watch(visibleOccurrencesProvider);
    final sourcesValue = ref.watch(calendarSyncSourcesProvider);
    final repository = ref.watch(calendarRepositoryProvider);

    if (ready && !_hydratedOffsets) {
      final viewport = ref.read(calendarControllerProvider).viewport;
      _hydratedOffsets = true;
      _initialViewportApplied = false;
      _restoreInitialViewport(verticalOffset: viewport.verticalOffset);
    }

    return Scaffold(
      body: SafeArea(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF101318), AppTheme.background],
            ),
          ),
          child: ready
              ? Column(
                  children: [
                    CalendarTopBar(
                      selectedMode: selectedMode,
                      zoomLevel: zoomLevel,
                      syncInProgress: syncInProgress,
                      onToday: () {
                        ref
                            .read(calendarControllerProvider.notifier)
                            .goToToday();
                        _alignNowIndicatorToCenter();
                      },
                      onZoomChanged: (value) {
                        _handleZoomLevelChanged(value);
                      },
                      onSourcesTap: () {
                        final sources =
                            sourcesValue.value ?? const <CalendarSyncSource>[];
                        showModalBottomSheet<void>(
                          context: context,
                          backgroundColor: AppTheme.panel,
                          isScrollControlled: true,
                          builder: (context) => Consumer(
                            builder: (context, ref, _) {
                              final currentOrientation = ref.watch(
                                calendarControllerProvider.select(
                                  (state) => state.viewport.timelineOrientation,
                                ),
                              );
                              return CalendarSettingsSheet(
                                sources: sources,
                                syncInProgress: syncInProgress,
                                timelineOrientation: currentOrientation,
                                onSync: () {
                                  Navigator.of(context).pop();
                                  ref
                                      .read(calendarControllerProvider.notifier)
                                      .syncVisibleRange();
                                },
                                onOrientationChanged: (enabled) {
                                  final focusDate =
                                      _currentViewportFocusDate() ??
                                      ref
                                          .read(calendarControllerProvider)
                                          .viewport
                                          .anchorDate;
                                  ref
                                      .read(calendarControllerProvider.notifier)
                                      .setTimelineOrientation(
                                        enabled
                                            ? CalendarTimelineOrientation
                                                  .vertical
                                            : CalendarTimelineOrientation
                                                  .horizontal,
                                        focusDate: focusDate,
                                      );
                                  _hydratedOffsets = false;
                                  _initialViewportApplied = false;
                                },
                                onToggleSource: (source, enabled) {
                                  return repository.setSourceEnabled(
                                    source.name,
                                    enabled,
                                  );
                                },
                              );
                            },
                          ),
                        );
                      },
                    ),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: !_initialViewportApplied,
                        child: Opacity(
                          opacity: _initialViewportApplied ? 1 : 0,
                          child: occurrencesValue.when(
                            data: (occurrences) => _buildTimeline(
                              context,
                              geometry,
                              occurrences,
                              repository,
                              zoomLevel,
                              timelineOrientation,
                            ),
                            loading: () => const Center(
                              child: CircularProgressIndicator(),
                            ),
                            error: (error, stackTrace) => Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text('Failed to load calendar: $error'),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : const Center(child: CircularProgressIndicator()),
        ),
      ),
    );
  }

  Widget _buildTimeline(
    BuildContext context,
    TimelineGeometry geometry,
    List<CalendarOccurrence> occurrences,
    CalendarRepository repository,
    double zoomLevel,
    CalendarTimelineOrientation timelineOrientation,
  ) {
    final draggedOccurrenceId = _activeTaskDrag?.occurrence.instanceId;
    final scrollBehavior = _timelineScrollBehavior(
      scrollEnabled: _activeTaskDrag == null,
    );
    final scrollPhysics = _timelineScrollPhysics(
      scrollEnabled: _activeTaskDrag == null,
    );
    final positioned = _layoutOccurrences(occurrences, geometry);
    final visiblePositioned = draggedOccurrenceId == null
        ? positioned
        : positioned
              .where(
                (item) => item.occurrence.instanceId != draggedOccurrenceId,
              )
              .toList();
    _latestVisiblePositioned = visiblePositioned;
    final laneCount = visiblePositioned.isEmpty
        ? 1
        : visiblePositioned.map((item) => item.lane).reduce(math.max) + 1;

    if (timelineOrientation == CalendarTimelineOrientation.vertical) {
      return _buildVerticalTimeline(
        context,
        geometry,
        repository,
        zoomLevel,
        visiblePositioned,
        laneCount,
        scrollBehavior,
        scrollPhysics,
      );
    }

    final timeline = LayoutBuilder(
      builder: (context, constraints) {
        final timelineViewportWidth = math.max(0.0, constraints.maxWidth);
        final horizontalScale = _timelineHorizontalScale(
          geometry,
          timelineViewportWidth,
          zoomLevel,
        );
        final timelineWidth = geometry.width * horizontalScale;
        _latestGeometry = geometry;
        _timelineViewportWidth = timelineViewportWidth;

        return Column(
          children: [
            Container(
              height: _headerHeight,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppTheme.panel,
                border: const Border(
                  top: BorderSide(color: AppTheme.border),
                  bottom: BorderSide(color: AppTheme.border),
                ),
              ),
              child: Stack(
                children: [
                  ScrollConfiguration(
                    behavior: scrollBehavior,
                    child: SingleChildScrollView(
                      key: _headerScrollKey,
                      controller: _headerScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: scrollPhysics,
                      child: SizedBox(
                        width: timelineWidth,
                        height: _headerHeight,
                        child: CustomPaint(
                          painter: HeaderPainter(
                            geometry: geometry,
                            horizontalScale: horizontalScale,
                            now: _now,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: StickyPrimaryHeaderRow(
                      geometry: geometry,
                      horizontalScale: horizontalScale,
                      scrollController: _headerScrollController,
                      viewportWidth: timelineViewportWidth,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final effectiveRowHeight = _rowHeight;
                  final activeLaneCount = math.max(
                    laneCount,
                    (_activeTaskDropCandidate?.lane ?? -1) + 1,
                  );
                  final availableContentHeight = math.max(
                    constraints.maxHeight - 32,
                    _rowHeight + 32,
                  );
                  final totalRowsHeight =
                      activeLaneCount * effectiveRowHeight +
                      math.max(0, activeLaneCount - 1) * _rowGap;
                  final hasVerticalOverflow =
                      totalRowsHeight > availableContentHeight;
                  final verticalScrollPhysics = _timelineScrollPhysics(
                    scrollEnabled:
                        _activeTaskDrag == null && hasVerticalOverflow,
                  );
                  final contentHeight =
                      math.max(availableContentHeight, totalRowsHeight) + 32;
                  const topInset = 16.0;

                  return Container(
                    decoration: BoxDecoration(
                      color: AppTheme.panel,
                      border: const Border(
                        top: BorderSide(color: AppTheme.border),
                        bottom: BorderSide(color: AppTheme.border),
                      ),
                    ),
                    child: ScrollConfiguration(
                      behavior: scrollBehavior,
                      child: Scrollbar(
                        controller: _bodyHorizontalController,
                        notificationPredicate: (notification) =>
                            notification.metrics.axis == Axis.horizontal,
                        thumbVisibility: _initialViewportApplied,
                        child: SingleChildScrollView(
                          key: _bodyHorizontalScrollKey,
                          controller: _bodyHorizontalController,
                          scrollDirection: Axis.horizontal,
                          physics: scrollPhysics,
                          child: SizedBox(
                            width: timelineWidth,
                            child: Scrollbar(
                              controller: _bodyVerticalController,
                              scrollbarOrientation: ScrollbarOrientation.right,
                              thumbVisibility: _initialViewportApplied,
                              child: SingleChildScrollView(
                                key: _bodyVerticalScrollKey,
                                controller: _bodyVerticalController,
                                physics: verticalScrollPhysics,
                                padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
                                child: SizedBox(
                                  width: timelineWidth,
                                  height: contentHeight,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTapDown: (details) {
                                      if (_isHorizontalOccurrenceHit(
                                        localPosition: details.localPosition,
                                        positionedOccurrences:
                                            visiblePositioned,
                                        horizontalScale: horizontalScale,
                                        timelineWidth: timelineWidth,
                                        topInset: topInset,
                                        rowHeight: effectiveRowHeight,
                                        rowGap: _rowGap,
                                      )) {
                                        return;
                                      }
                                      _showCreatePreview(
                                        geometry: geometry,
                                        tapDx: details.localPosition.dx,
                                        tapDy: details.localPosition.dy,
                                        horizontalScale: horizontalScale,
                                        topInset: topInset,
                                        rowHeight: effectiveRowHeight,
                                        rowGap: _rowGap,
                                      );
                                    },
                                    onTapCancel: _clearCreatePreview,
                                    onTapUp: (details) {
                                      if (_isHorizontalOccurrenceHit(
                                        localPosition: details.localPosition,
                                        positionedOccurrences:
                                            visiblePositioned,
                                        horizontalScale: horizontalScale,
                                        timelineWidth: timelineWidth,
                                        topInset: topInset,
                                        rowHeight: effectiveRowHeight,
                                        rowGap: _rowGap,
                                      )) {
                                        return;
                                      }
                                      _createTask(
                                        context,
                                        geometry: geometry,
                                        tapDx: details.localPosition.dx,
                                        tapDy: details.localPosition.dy,
                                        repository: repository,
                                        horizontalScale: horizontalScale,
                                        topInset: topInset,
                                        rowHeight: effectiveRowHeight,
                                        rowGap: _rowGap,
                                      );
                                    },
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: CustomPaint(
                                            painter: TimelineGridPainter(
                                              geometry: geometry,
                                              laneCount: activeLaneCount,
                                              topInset: topInset,
                                              rowHeight: effectiveRowHeight,
                                              rowGap: _rowGap,
                                              horizontalScale: horizontalScale,
                                            ),
                                          ),
                                        ),
                                        if (_activeTaskDropCandidate
                                            case final candidate?)
                                          Positioned(
                                            left: candidate.left,
                                            top: candidate.top,
                                            width: candidate.width,
                                            height: effectiveRowHeight,
                                            child: IgnorePointer(
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: candidate.isValid
                                                      ? AppTheme.accentBlue
                                                            .withValues(
                                                              alpha: 0.12,
                                                            )
                                                      : AppTheme.accentRed
                                                            .withValues(
                                                              alpha: 0.10,
                                                            ),
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  border: Border.all(
                                                    color: candidate.isValid
                                                        ? AppTheme.accentBlue
                                                        : AppTheme.accentRed,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (_activeCreatePreview
                                            case final createPreview?
                                            when _activeTaskDrag == null)
                                          Positioned(
                                            left: createPreview.left,
                                            top: createPreview.top,
                                            width: createPreview.width,
                                            height: createPreview.height,
                                            child: IgnorePointer(
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: AppTheme.accentBlue
                                                      .withValues(alpha: 0.12),
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  border: Border.all(
                                                    color: AppTheme.accentBlue,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ...visiblePositioned.map((item) {
                                          final displayedItem =
                                              _displayOccurrence(
                                                item,
                                                geometry,
                                              );
                                          final left =
                                              displayedItem.left *
                                              horizontalScale;
                                          return Positioned(
                                            left: left,
                                            top:
                                                topInset +
                                                displayedItem.lane *
                                                    (effectiveRowHeight +
                                                        _rowGap),
                                            width: math.min(
                                              displayedItem.width *
                                                  horizontalScale,
                                              timelineWidth - left,
                                            ),
                                            height: effectiveRowHeight,
                                            child: TimelineTaskCard(
                                              key: ValueKey(
                                                'h-${displayedItem.occurrence.instanceId}',
                                              ),
                                              occurrence:
                                                  displayedItem.occurrence,
                                              axis: Axis.horizontal,
                                              isDragging:
                                                  _activeTaskDrag
                                                      ?.occurrence
                                                      .instanceId ==
                                                  displayedItem
                                                      .occurrence
                                                      .instanceId,
                                              onTap: () => _editTask(
                                                context,
                                                occurrence:
                                                    displayedItem.occurrence,
                                                repository: repository,
                                              ),
                                              onDelete: () =>
                                                  repository.deleteTask(
                                                    displayedItem
                                                        .occurrence
                                                        .task,
                                                  ),
                                              onMoveStart: () => _startOccurrenceDrag(
                                                displayedItem,
                                                left: left,
                                                top:
                                                    topInset +
                                                    displayedItem.lane *
                                                        (effectiveRowHeight +
                                                            _rowGap),
                                                width: math.min(
                                                  displayedItem.width *
                                                      horizontalScale,
                                                  timelineWidth - left,
                                                ),
                                                height: effectiveRowHeight,
                                                geometry: geometry,
                                                horizontalScale:
                                                    horizontalScale,
                                                timelineWidth: timelineWidth,
                                                topInset: topInset,
                                                rowHeight: effectiveRowHeight,
                                                rowGap: _rowGap,
                                                positionedOccurrences:
                                                    visiblePositioned
                                                        .where(
                                                          (candidate) =>
                                                              candidate
                                                                  .occurrence
                                                                  .instanceId !=
                                                              displayedItem
                                                                  .occurrence
                                                                  .instanceId,
                                                        )
                                                        .toList(),
                                              ),
                                              onMoveUpdate: (delta) =>
                                                  _updateOccurrenceDrag(
                                                    delta,
                                                    geometry: geometry,
                                                    horizontalScale:
                                                        horizontalScale,
                                                    timelineWidth:
                                                        timelineWidth,
                                                    topInset: topInset,
                                                    rowHeight:
                                                        effectiveRowHeight,
                                                    rowGap: _rowGap,
                                                    positionedOccurrences:
                                                        visiblePositioned
                                                            .where(
                                                              (candidate) =>
                                                                  candidate
                                                                      .occurrence
                                                                      .instanceId !=
                                                                  item
                                                                      .occurrence
                                                                      .instanceId,
                                                            )
                                                            .toList(),
                                                  ),
                                              onMoveEnd: () =>
                                                  _finishOccurrenceDrag(
                                                    repository,
                                                  ),
                                              onMoveCancel:
                                                  _cancelOccurrenceDrag,
                                              onResizeBegin: () =>
                                                  _beginOccurrenceResize(
                                                    item.occurrence,
                                                  ),
                                              onResizeStart: (dx) =>
                                                  _resizeOccurrence(
                                                    _activeResizeOccurrence ??
                                                        displayedItem
                                                            .occurrence,
                                                    geometry,
                                                    dx,
                                                    resizeStart: true,
                                                    horizontalScale:
                                                        horizontalScale,
                                                  ),
                                              onResizeEnd: (dx) =>
                                                  _resizeOccurrence(
                                                    _activeResizeOccurrence ??
                                                        displayedItem
                                                            .occurrence,
                                                    geometry,
                                                    dx,
                                                    resizeStart: false,
                                                    horizontalScale:
                                                        horizontalScale,
                                                  ),
                                              onResizeFinish: () =>
                                                  _commitOccurrenceResize(
                                                    repository,
                                                  ),
                                              onResizeCancel:
                                                  _cancelOccurrenceResize,
                                            ),
                                          );
                                        }),
                                        if (_activeTaskDrag case final drag?)
                                          Positioned(
                                            left: drag.previewLeft,
                                            top: drag.previewTop,
                                            width: drag.width,
                                            height: drag.height,
                                            child: IgnorePointer(
                                              child: Opacity(
                                                opacity:
                                                    _activeTaskDropCandidate
                                                            ?.isValid ??
                                                        false
                                                    ? 0.94
                                                    : 0.62,
                                                child: TimelineTaskCard(
                                                  occurrence: drag.occurrence,
                                                  axis: Axis.horizontal,
                                                  isPreview: true,
                                                  onTap: () {},
                                                  onDelete: () {},
                                                  onMoveStart: () {},
                                                  onMoveUpdate: (_) {},
                                                  onMoveEnd: () {},
                                                  onMoveCancel: () {},
                                                  onResizeBegin: () {},
                                                  onResizeStart: (_) {},
                                                  onResizeEnd: (_) {},
                                                  onResizeFinish: () {},
                                                  onResizeCancel: () {},
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (_now.isAfter(geometry.start) &&
                                            _now.isBefore(geometry.end))
                                          Positioned(
                                            left:
                                                geometry.positionOf(_now) *
                                                    horizontalScale -
                                                28,
                                            top: 0,
                                            bottom: 0,
                                            width: 56,
                                            child: IgnorePointer(
                                              child: Column(
                                                children: [
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          top: 3,
                                                          bottom: 3,
                                                        ),
                                                    child: Text(
                                                      '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}:${_now.second.toString().padLeft(2, '0')}',
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        color:
                                                            AppTheme.accentRed,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        height: 1,
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child: Center(
                                                      child: Container(
                                                        width: 1,
                                                        color:
                                                            AppTheme.accentRed,
                                                      ),
                                                    ),
                                                  ),
                                                ],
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
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );

    return timeline;
  }

  Widget _buildVerticalTimeline(
    BuildContext context,
    TimelineGeometry geometry,
    CalendarRepository repository,
    double zoomLevel,
    List<PositionedOccurrence> visiblePositioned,
    int laneCount,
    ScrollBehavior scrollBehavior,
    ScrollPhysics scrollPhysics,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight = math.max(0.0, constraints.maxHeight);
        final verticalScale = _timelineHorizontalScale(
          geometry,
          viewportHeight,
          zoomLevel,
        );
        final timelineHeight = geometry.width * verticalScale;
        final activeLaneCount = math.max(
          laneCount,
          (_activeTaskDropCandidate?.lane ?? -1) + 1,
        );
        final laneExtent = _verticalLaneWidth + _verticalLaneGap;
        final lanesWidth =
            activeLaneCount * _verticalLaneWidth +
            math.max(0, activeLaneCount - 1) * _verticalLaneGap +
            _verticalLaneInset * 2;

        _latestGeometry = geometry;
        _timelineViewportWidth = viewportHeight;

        return Row(
          children: [
            Container(
              width: _verticalHeaderWidth,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: AppTheme.panel,
                border: const Border(
                  top: BorderSide(color: AppTheme.border),
                  bottom: BorderSide(color: AppTheme.border),
                  right: BorderSide(color: AppTheme.border),
                ),
              ),
              child: ScrollConfiguration(
                behavior: scrollBehavior,
                child: SingleChildScrollView(
                  key: _headerScrollKey,
                  controller: _headerScrollController,
                  physics: scrollPhysics,
                  child: SizedBox(
                    width: _verticalHeaderWidth,
                    height: timelineHeight,
                    child: CustomPaint(
                      painter: VerticalHeaderPainter(
                        geometry: geometry,
                        verticalScale: verticalScale,
                        now: _now,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.panel,
                  border: const Border(
                    top: BorderSide(color: AppTheme.border),
                    bottom: BorderSide(color: AppTheme.border),
                  ),
                ),
                child: ScrollConfiguration(
                  behavior: scrollBehavior,
                  child: Scrollbar(
                    controller: _bodyVerticalController,
                    scrollbarOrientation: ScrollbarOrientation.right,
                    notificationPredicate: (notification) =>
                        notification.metrics.axis == Axis.vertical,
                    thumbVisibility: _initialViewportApplied,
                    child: Scrollbar(
                      controller: _bodyHorizontalController,
                      notificationPredicate: (notification) =>
                          notification.metrics.axis == Axis.horizontal,
                      thumbVisibility: _initialViewportApplied,
                      child: SingleChildScrollView(
                        key: _bodyHorizontalScrollKey,
                        controller: _bodyHorizontalController,
                        scrollDirection: Axis.horizontal,
                        physics: scrollPhysics,
                        child: SizedBox(
                          width: math.max(
                            constraints.maxWidth - _verticalHeaderWidth - 12,
                            lanesWidth,
                          ),
                          child: SingleChildScrollView(
                            key: _bodyVerticalScrollKey,
                            controller: _bodyVerticalController,
                            physics: scrollPhysics,
                            padding: const EdgeInsets.only(bottom: 24),
                            child: SizedBox(
                              width: math.max(
                                constraints.maxWidth -
                                    _verticalHeaderWidth -
                                    12,
                                lanesWidth,
                              ),
                              height: timelineHeight,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (details) {
                                  if (_isVerticalOccurrenceHit(
                                    localPosition: details.localPosition,
                                    positionedOccurrences: visiblePositioned,
                                    verticalScale: verticalScale,
                                    laneWidth: _verticalLaneWidth,
                                    laneGap: _verticalLaneGap,
                                  )) {
                                    return;
                                  }
                                  _showCreatePreviewVertical(
                                    geometry: geometry,
                                    tapDx: details.localPosition.dx,
                                    tapDy: details.localPosition.dy,
                                    verticalScale: verticalScale,
                                    laneWidth: _verticalLaneWidth,
                                    laneGap: _verticalLaneGap,
                                  );
                                },
                                onTapCancel: _clearCreatePreview,
                                onTapUp: (details) {
                                  if (_isVerticalOccurrenceHit(
                                    localPosition: details.localPosition,
                                    positionedOccurrences: visiblePositioned,
                                    verticalScale: verticalScale,
                                    laneWidth: _verticalLaneWidth,
                                    laneGap: _verticalLaneGap,
                                  )) {
                                    return;
                                  }
                                  _createTaskVertical(
                                    context,
                                    geometry: geometry,
                                    tapDx: details.localPosition.dx,
                                    tapDy: details.localPosition.dy,
                                    repository: repository,
                                    verticalScale: verticalScale,
                                    laneWidth: _verticalLaneWidth,
                                    laneGap: _verticalLaneGap,
                                  );
                                },
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter: VerticalTimelineGridPainter(
                                          geometry: geometry,
                                          laneCount: activeLaneCount,
                                          verticalScale: verticalScale,
                                          laneWidth: _verticalLaneWidth,
                                          laneGap: _verticalLaneGap,
                                          laneInset: _verticalLaneInset,
                                        ),
                                      ),
                                    ),
                                    if (_activeTaskDropCandidate
                                        case final candidate?)
                                      Positioned(
                                        left: candidate.left,
                                        top: candidate.top,
                                        width: candidate.width,
                                        height: candidate.height,
                                        child: IgnorePointer(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: candidate.isValid
                                                  ? AppTheme.accentBlue
                                                        .withValues(alpha: 0.12)
                                                  : AppTheme.accentRed
                                                        .withValues(
                                                          alpha: 0.10,
                                                        ),
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color: candidate.isValid
                                                    ? AppTheme.accentBlue
                                                    : AppTheme.accentRed,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (_activeCreatePreview
                                        case final createPreview?
                                        when _activeTaskDrag == null)
                                      Positioned(
                                        left: createPreview.left,
                                        top: createPreview.top,
                                        width: createPreview.width,
                                        height: createPreview.height,
                                        child: IgnorePointer(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: AppTheme.accentBlue
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color: AppTheme.accentBlue,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ...visiblePositioned.map((item) {
                                      final effectiveOccurrence =
                                          _activeResizePreviewOccurrence
                                                  ?.instanceId ==
                                              item.occurrence.instanceId
                                          ? _activeResizePreviewOccurrence!
                                          : item.occurrence;
                                      final top =
                                          geometry.positionOf(
                                            effectiveOccurrence.start,
                                          ) *
                                          verticalScale;
                                      final left =
                                          _verticalLaneInset +
                                          item.lane * laneExtent;
                                      final height = math.max(
                                        effectiveOccurrence.duration.inMinutes *
                                            geometry.pixelsPerMinute *
                                            verticalScale,
                                        44.0,
                                      );
                                      return Positioned(
                                        left: left,
                                        top: top,
                                        width: _verticalLaneWidth,
                                        height: height,
                                        child: TimelineTaskCard(
                                          key: ValueKey(
                                            'v-${item.occurrence.instanceId}',
                                          ),
                                          occurrence: effectiveOccurrence,
                                          axis: Axis.vertical,
                                          isDragging:
                                              _activeTaskDrag
                                                  ?.occurrence
                                                  .instanceId ==
                                              item.occurrence.instanceId,
                                          onTap: () => _editTask(
                                            context,
                                            occurrence: item.occurrence,
                                            repository: repository,
                                          ),
                                          onDelete: () => repository.deleteTask(
                                            item.occurrence.task,
                                          ),
                                          onMoveStart: () =>
                                              _startOccurrenceDrag(
                                                item,
                                                left: left,
                                                top: top,
                                                width: _verticalLaneWidth,
                                                height: height,
                                                geometry: geometry,
                                                horizontalScale: verticalScale,
                                                timelineWidth: timelineHeight,
                                                topInset: 0,
                                                rowHeight: _verticalLaneWidth,
                                                rowGap: _verticalLaneGap,
                                                positionedOccurrences:
                                                    visiblePositioned
                                                        .where(
                                                          (candidate) =>
                                                              candidate
                                                                  .occurrence
                                                                  .instanceId !=
                                                              item
                                                                  .occurrence
                                                                  .instanceId,
                                                        )
                                                        .toList(),
                                              ),
                                          onMoveUpdate: (delta) =>
                                              _updateOccurrenceDrag(
                                                delta,
                                                geometry: geometry,
                                                horizontalScale: verticalScale,
                                                timelineWidth: timelineHeight,
                                                topInset: 0,
                                                rowHeight: _verticalLaneWidth,
                                                rowGap: _verticalLaneGap,
                                                positionedOccurrences:
                                                    visiblePositioned
                                                        .where(
                                                          (candidate) =>
                                                              candidate
                                                                  .occurrence
                                                                  .instanceId !=
                                                              item
                                                                  .occurrence
                                                                  .instanceId,
                                                        )
                                                        .toList(),
                                              ),
                                          onMoveEnd: () =>
                                              _finishOccurrenceDrag(repository),
                                          onMoveCancel: _cancelOccurrenceDrag,
                                          onResizeBegin: () =>
                                              _beginOccurrenceResize(
                                                item.occurrence,
                                              ),
                                          onResizeStart: (delta) =>
                                              _resizeOccurrence(
                                                _activeResizeOccurrence ??
                                                    item.occurrence,
                                                geometry,
                                                delta,
                                                resizeStart: true,
                                                horizontalScale: verticalScale,
                                              ),
                                          onResizeEnd: (delta) =>
                                              _resizeOccurrence(
                                                _activeResizeOccurrence ??
                                                    item.occurrence,
                                                geometry,
                                                delta,
                                                resizeStart: false,
                                                horizontalScale: verticalScale,
                                              ),
                                          onResizeFinish: () =>
                                              _commitOccurrenceResize(
                                                repository,
                                              ),
                                          onResizeCancel:
                                              _cancelOccurrenceResize,
                                        ),
                                      );
                                    }),
                                    if (_activeTaskDrag case final drag?)
                                      Positioned(
                                        left: drag.previewLeft,
                                        top: drag.previewTop,
                                        width: drag.width,
                                        height: drag.height,
                                        child: IgnorePointer(
                                          child: Opacity(
                                            opacity:
                                                _activeTaskDropCandidate
                                                        ?.isValid ??
                                                    false
                                                ? 0.94
                                                : 0.62,
                                            child: TimelineTaskCard(
                                              occurrence: drag.occurrence,
                                              axis: Axis.vertical,
                                              isPreview: true,
                                              onTap: () {},
                                              onDelete: () {},
                                              onMoveStart: () {},
                                              onMoveUpdate: (_) {},
                                              onMoveEnd: () {},
                                              onMoveCancel: () {},
                                              onResizeBegin: () {},
                                              onResizeStart: (_) {},
                                              onResizeEnd: (_) {},
                                              onResizeFinish: () {},
                                              onResizeCancel: () {},
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (_now.isAfter(geometry.start) &&
                                        _now.isBefore(geometry.end))
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        top:
                                            geometry.positionOf(_now) *
                                                verticalScale -
                                            14,
                                        height: 28,
                                        child: IgnorePointer(
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 52,
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}',
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    color: AppTheme.accentRed,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Container(
                                                  height: 1,
                                                  color: AppTheme.accentRed,
                                                ),
                                              ),
                                            ],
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
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _restoreInitialViewport({required double verticalOffset}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (!_bodyHorizontalController.hasClients ||
          !_headerScrollController.hasClients) {
        _restoreInitialViewport(verticalOffset: verticalOffset);
        return;
      }
      final geometry = ref.read(timelineGeometryProvider);
      final viewport = ref.read(calendarControllerProvider).viewport;
      final focusDate = viewport.anchorDate;
      if (focusDate.isBefore(geometry.start) ||
          !focusDate.isBefore(geometry.end)) {
        ref.read(calendarControllerProvider.notifier).goToToday();
        _restoreInitialViewport(verticalOffset: verticalOffset);
        return;
      }
      final timeAxisController = _isVerticalTimeline
          ? _bodyVerticalController
          : _bodyHorizontalController;
      final horizontalScale = _timelineHorizontalScale(
        geometry,
        timeAxisController.position.viewportDimension,
        ref.read(calendarControllerProvider).viewport.zoomLevel,
      );
      final viewportDimension = timeAxisController.position.viewportDimension;
      if (viewportDimension <= 0) {
        _restoreInitialViewport(verticalOffset: verticalOffset);
        return;
      }
      final targetOffset =
          geometry.positionOf(focusDate) * horizontalScale -
          viewportDimension / 2;
      _jumpToOffsets(
        horizontalOffset: _isVerticalTimeline
            ? viewport.horizontalOffset
            : targetOffset,
        verticalOffset: _isVerticalTimeline ? targetOffset : verticalOffset,
        persist: true,
      );
      if (!_initialViewportApplied) {
        setState(() {
          _initialViewportApplied = true;
        });
      }
    });
  }

  void _showCreatePreview({
    required TimelineGeometry geometry,
    required double tapDx,
    required double tapDy,
    required double horizontalScale,
    required double topInset,
    required double rowHeight,
    required double rowGap,
  }) {
    final start = _creationStartForOffset(
      geometry: geometry,
      offset: tapDx / horizontalScale,
    );
    final previewDuration = geometry.slot;
    final lane = _laneForVerticalOffset(
      previewTop: tapDy,
      topInset: topInset,
      rowHeight: rowHeight,
      rowGap: rowGap,
    );
    final previewLeft = geometry.positionOf(start) * horizontalScale;
    final previewWidth =
        math.max(previewDuration.inMinutes * geometry.pixelsPerMinute, 1) *
        horizontalScale;
    final preview = TaskDropCandidate(
      lane: lane,
      left: previewLeft,
      top: topInset + lane * (rowHeight + rowGap),
      width: previewWidth,
      height: rowHeight,
      start: start,
      end: start.add(previewDuration),
      isValid: true,
    );
    setState(() {
      _activeCreatePreview = preview;
    });
  }

  void _showCreatePreviewVertical({
    required TimelineGeometry geometry,
    required double tapDx,
    required double tapDy,
    required double verticalScale,
    required double laneWidth,
    required double laneGap,
  }) {
    final start = _creationStartForOffset(
      geometry: geometry,
      offset: math.max(0, tapDy) / verticalScale,
    );
    final previewDuration = geometry.slot;
    final lane = _laneForHorizontalOffset(
      previewLeft: tapDx,
      laneWidth: laneWidth,
      laneGap: laneGap,
    );
    final previewTop = geometry.positionOf(start) * verticalScale;
    final previewHeight =
        math.max(previewDuration.inMinutes * geometry.pixelsPerMinute, 1) *
        verticalScale;
    final preview = TaskDropCandidate(
      lane: lane,
      left: _verticalLaneInset + lane * (laneWidth + laneGap),
      top: previewTop,
      width: laneWidth,
      height: previewHeight,
      start: start,
      end: start.add(previewDuration),
      isValid: true,
    );
    setState(() {
      _activeCreatePreview = preview;
    });
  }

  void _clearCreatePreview() {
    if (_activeCreatePreview == null) {
      return;
    }
    setState(() {
      _activeCreatePreview = null;
    });
  }

  Future<void> _createTask(
    BuildContext context, {
    required TimelineGeometry geometry,
    required double tapDx,
    required double tapDy,
    required CalendarRepository repository,
    required double horizontalScale,
    required double topInset,
    required double rowHeight,
    required double rowGap,
  }) async {
    _showCreatePreview(
      geometry: geometry,
      tapDx: tapDx,
      tapDy: tapDy,
      horizontalScale: horizontalScale,
      topInset: topInset,
      rowHeight: rowHeight,
      rowGap: rowGap,
    );
    final preview = _activeCreatePreview;
    final start =
        preview?.start ??
        _creationStartForOffset(
          geometry: geometry,
          offset: tapDx / horizontalScale,
        );
    final end =
        preview?.end ?? start.add(_defaultDurationForMode(geometry.mode));
    final lane =
        preview?.lane ??
        _laneForVerticalOffset(
          previewTop: tapDy,
          topInset: topInset,
          rowHeight: rowHeight,
          rowGap: rowGap,
        );
    try {
      final result = await showTaskEditorDialog(
        context,
        start: start,
        end: end,
      );
      if (result?.intent == TaskEditorIntent.save && result?.task != null) {
        final task = result!.task!;
        await repository.saveTask(task.copyWith(laneIndex: lane));
      }
    } finally {
      if (mounted && _activeCreatePreview != null) {
        setState(() {
          _activeCreatePreview = null;
        });
      }
    }
  }

  Future<void> _createTaskVertical(
    BuildContext context, {
    required TimelineGeometry geometry,
    required double tapDx,
    required double tapDy,
    required CalendarRepository repository,
    required double verticalScale,
    required double laneWidth,
    required double laneGap,
  }) async {
    _showCreatePreviewVertical(
      geometry: geometry,
      tapDx: tapDx,
      tapDy: tapDy,
      verticalScale: verticalScale,
      laneWidth: laneWidth,
      laneGap: laneGap,
    );
    final preview = _activeCreatePreview;
    final start =
        preview?.start ??
        _creationStartForOffset(
          geometry: geometry,
          offset: math.max(0, tapDy) / verticalScale,
        );
    final end =
        preview?.end ?? start.add(_defaultDurationForMode(geometry.mode));
    final lane =
        preview?.lane ??
        _laneForHorizontalOffset(
          previewLeft: tapDx,
          laneWidth: laneWidth,
          laneGap: laneGap,
        );
    try {
      final result = await showTaskEditorDialog(
        context,
        start: start,
        end: end,
      );
      if (result?.intent == TaskEditorIntent.save && result?.task != null) {
        final task = result!.task!;
        await repository.saveTask(task.copyWith(laneIndex: lane));
      }
    } finally {
      if (mounted && _activeCreatePreview != null) {
        setState(() {
          _activeCreatePreview = null;
        });
      }
    }
  }

  Future<void> _editTask(
    BuildContext context, {
    required CalendarOccurrence occurrence,
    required CalendarRepository repository,
  }) async {
    final result = await showTaskEditorDialog(
      context,
      start: occurrence.start,
      end: occurrence.end,
      existingTask: occurrence.task.copyWith(
        startDateTime: occurrence.start,
        endDateTime: occurrence.end,
      ),
    );
    if (result == null) {
      return;
    }
    if (result.intent == TaskEditorIntent.delete) {
      await repository.deleteTask(occurrence.task);
      return;
    }
    if (result.intent == TaskEditorIntent.save && result.task != null) {
      await repository.saveTask(result.task!);
    }
  }

  void _startOccurrenceDrag(
    PositionedOccurrence occurrence, {
    required double left,
    required double top,
    required double width,
    required double height,
    required TimelineGeometry geometry,
    required double horizontalScale,
    required double timelineWidth,
    required double topInset,
    required double rowHeight,
    required double rowGap,
    required List<PositionedOccurrence> positionedOccurrences,
  }) {
    final session = TaskDragSession(
      occurrence: occurrence.occurrence,
      width: width,
      height: height,
      originLeft: left,
      originTop: top,
      previewLeft: left,
      previewTop: top,
    );
    setState(() {
      _activeTaskDrag = session;
      _activeTaskDropCandidate = _buildTaskDropCandidate(
        session,
        geometry: geometry,
        horizontalScale: horizontalScale,
        timelineWidth: timelineWidth,
        topInset: topInset,
        rowHeight: rowHeight,
        rowGap: rowGap,
        positionedOccurrences: positionedOccurrences,
      );
    });
  }

  void _updateOccurrenceDrag(
    Offset delta, {
    required TimelineGeometry geometry,
    required double horizontalScale,
    required double timelineWidth,
    required double topInset,
    required double rowHeight,
    required double rowGap,
    required List<PositionedOccurrence> positionedOccurrences,
  }) {
    final drag = _activeTaskDrag;
    if (drag == null) {
      return;
    }
    final updatedSession = drag.copyWith(
      previewLeft: drag.previewLeft + delta.dx,
      previewTop: drag.previewTop + delta.dy,
    );
    setState(() {
      _activeTaskDrag = updatedSession;
      _activeTaskDropCandidate = _buildTaskDropCandidate(
        updatedSession,
        geometry: geometry,
        horizontalScale: horizontalScale,
        timelineWidth: timelineWidth,
        topInset: topInset,
        rowHeight: rowHeight,
        rowGap: rowGap,
        positionedOccurrences: positionedOccurrences,
      );
    });
  }

  Future<void> _finishOccurrenceDrag(CalendarRepository repository) async {
    final drag = _activeTaskDrag;
    final candidate = _activeTaskDropCandidate;
    _activeTaskDrag = null;
    _activeTaskDropCandidate = null;
    if (mounted) {
      setState(() {});
    }
    if (drag == null || candidate == null || !candidate.isValid) {
      return;
    }
    final currentLane = drag.occurrence.task.laneIndex ?? 0;
    if (candidate.start == drag.occurrence.start &&
        candidate.end == drag.occurrence.end &&
        candidate.lane == currentLane) {
      return;
    }
    await repository.saveTask(
      drag.occurrence.task.copyWith(
        startDateTime: candidate.start,
        endDateTime: candidate.end,
        updatedAt: DateTime.now(),
        laneIndex: candidate.lane,
      ),
    );
  }

  void _cancelOccurrenceDrag() {
    if (_activeTaskDrag == null && _activeTaskDropCandidate == null) {
      return;
    }
    setState(() {
      _activeTaskDrag = null;
      _activeTaskDropCandidate = null;
    });
  }

  void _beginOccurrenceResize(CalendarOccurrence occurrence) {
    _cancelOccurrenceDrag();
    setState(() {
      _activeResizeOccurrence = occurrence;
      _activeResizePreviewOccurrence = occurrence;
    });
  }

  Future<void> _commitOccurrenceResize(CalendarRepository repository) async {
    final original = _activeResizeOccurrence;
    final preview = _activeResizePreviewOccurrence;
    _activeResizeOccurrence = null;
    _activeResizePreviewOccurrence = null;
    if (mounted) {
      setState(() {});
    }
    if (original == null || preview == null) {
      return;
    }
    if (original.start == preview.start && original.end == preview.end) {
      return;
    }
    await repository.saveTask(
      original.task.copyWith(
        startDateTime: preview.start,
        endDateTime: preview.end,
        updatedAt: DateTime.now(),
      ),
    );
  }

  void _cancelOccurrenceResize() {
    if (_activeResizeOccurrence == null &&
        _activeResizePreviewOccurrence == null) {
      return;
    }
    setState(() {
      _activeResizeOccurrence = null;
      _activeResizePreviewOccurrence = null;
    });
  }

  TaskDropCandidate _buildTaskDropCandidate(
    TaskDragSession session, {
    required double horizontalScale,
    required TimelineGeometry geometry,
    required double timelineWidth,
    required double topInset,
    required double rowHeight,
    required double rowGap,
    required List<PositionedOccurrence> positionedOccurrences,
  }) {
    final effectivePositionedOccurrences = _latestVisiblePositioned
        .where(
          (item) => item.occurrence.instanceId != session.occurrence.instanceId,
        )
        .toList();
    final occupiedLanes = effectivePositionedOccurrences
        .map(
          (item) => OccupiedTaskLane(
            lane: item.lane,
            start: item.occurrence.start,
            end: item.occurrence.end,
            taskTitle: item.occurrence.task.title,
            instanceId: item.occurrence.instanceId,
          ),
        )
        .toList();
    final resolved = _isVerticalTimeline
        ? resolveVerticalTaskDropCandidate(
            occurrence: session.occurrence,
            previewLeft: session.previewLeft,
            previewTop: session.previewTop,
            width: session.width,
            height: session.height,
            verticalScale: horizontalScale,
            geometry: geometry,
            timelineHeight: timelineWidth,
            laneWidth: rowHeight,
            laneGap: rowGap,
            laneInset: _verticalLaneInset,
            occupiedLanes: occupiedLanes,
          )
        : resolveTaskDropCandidate(
            occurrence: session.occurrence,
            previewLeft: session.previewLeft,
            previewTop: session.previewTop,
            width: session.width,
            horizontalScale: horizontalScale,
            geometry: geometry,
            timelineWidth: timelineWidth,
            topInset: topInset,
            rowHeight: rowHeight,
            rowGap: rowGap,
            occupiedLanes: occupiedLanes,
          );
    final effectiveLane = _resolveEffectiveDropLane(
      positionedOccurrences: effectivePositionedOccurrences,
      movingOccurrence: session.occurrence,
      candidateStart: resolved.start,
      candidateEnd: resolved.end,
      requestedLane: resolved.lane,
    );
    PositionedOccurrence? renderedCollision;
    for (final item in effectivePositionedOccurrences) {
      if (item.lane != resolved.lane) {
        continue;
      }
      final overlapsInResolvedLane =
          resolved.start.isBefore(item.occurrence.end) &&
          resolved.end.isAfter(item.occurrence.start);
      if (overlapsInResolvedLane) {
        renderedCollision = item;
        break;
      }
    }
    final staysInRequestedLane = effectiveLane == resolved.lane;
    final hasRenderedCollision = renderedCollision != null;
    final finalIsValid =
        resolved.isValid && staysInRequestedLane && !hasRenderedCollision;
    final finalInvalidReason = !resolved.isValid
        ? resolved.invalidReason
        : !staysInRequestedLane
        ? 'requested-lane=${resolved.lane} resolves-to-lane=$effectiveLane'
        : hasRenderedCollision
        ? 'rendered-overlap lane=${resolved.lane} '
              'with="${renderedCollision.occurrence.task.title}" '
              'instance=${renderedCollision.occurrence.instanceId} '
              'range=${renderedCollision.occurrence.start} -> ${renderedCollision.occurrence.end}'
        : null;
    return TaskDropCandidate(
      lane: resolved.lane,
      left: resolved.left,
      top: resolved.top,
      width: resolved.width,
      height: resolved.height,
      start: resolved.start,
      end: resolved.end,
      isValid: finalIsValid,
      invalidReason: finalInvalidReason,
    );
  }

  int _resolveEffectiveDropLane({
    required List<PositionedOccurrence> positionedOccurrences,
    required CalendarOccurrence movingOccurrence,
    required DateTime candidateStart,
    required DateTime candidateEnd,
    required int requestedLane,
  }) {
    final seededResolvedLanes = <String, int>{
      for (final item in positionedOccurrences)
        item.occurrence.instanceId: item.lane,
    };
    final simulatedOccurrences =
        [
          for (final item in positionedOccurrences) item.occurrence,
          movingOccurrence.copyWith(
            start: candidateStart,
            end: candidateEnd,
            task: movingOccurrence.task.copyWith(
              startDateTime: candidateStart,
              endDateTime: candidateEnd,
              laneIndex: requestedLane,
            ),
          ),
        ]..sort((a, b) {
          final byStart = a.start.compareTo(b.start);
          if (byStart != 0) {
            return byStart;
          }
          final byEnd = a.end.compareTo(b.end);
          if (byEnd != 0) {
            return byEnd;
          }
          return a.instanceId.compareTo(b.instanceId);
        });

    final laneEnds = <DateTime>[];
    final nextResolvedLanes = <String, int>{};
    final emptyLaneStart = simulatedOccurrences.first.start;
    for (final occurrence in simulatedOccurrences) {
      final preferredLane =
          occurrence.task.laneIndex ??
          seededResolvedLanes[occurrence.instanceId] ??
          0;
      var lane = math.max(0, preferredLane);
      while (laneEnds.length <= lane) {
        laneEnds.add(emptyLaneStart);
      }
      for (; lane < laneEnds.length; lane++) {
        if (!occurrence.start.isBefore(laneEnds[lane])) {
          break;
        }
      }
      if (lane == laneEnds.length) {
        laneEnds.add(occurrence.end);
      } else {
        laneEnds[lane] = occurrence.end;
      }
      nextResolvedLanes[occurrence.instanceId] = lane;
    }
    return nextResolvedLanes[movingOccurrence.instanceId] ?? requestedLane;
  }

  Future<void> _resizeOccurrence(
    CalendarOccurrence occurrence,
    TimelineGeometry geometry,
    double dx, {
    required bool resizeStart,
    required double horizontalScale,
  }) async {
    final baseOccurrence = _activeResizeOccurrence ?? occurrence;
    final delta = geometry.deltaForPixels(
      dx / horizontalScale / resizeDragSensitivityForMode(geometry.mode),
    );
    DateTime nextStart = baseOccurrence.start;
    DateTime nextEnd = baseOccurrence.end;
    if (resizeStart) {
      nextStart = snapResizeDateTime(
        geometry: geometry,
        dateTime: baseOccurrence.start.add(delta),
      );
      if (!nextStart.isBefore(nextEnd)) {
        nextStart = minimumResizeStart(nextEnd, geometry.mode);
      }
    } else {
      nextEnd = snapResizeDateTime(
        geometry: geometry,
        dateTime: baseOccurrence.end.add(delta),
      );
      if (!nextEnd.isAfter(nextStart)) {
        nextEnd = minimumResizeEnd(nextStart, geometry.mode);
      }
    }
    setState(() {
      _activeResizePreviewOccurrence = baseOccurrence.copyWith(
        start: nextStart,
        end: nextEnd,
        task: baseOccurrence.task.copyWith(
          startDateTime: nextStart,
          endDateTime: nextEnd,
        ),
      );
    });
  }

  PositionedOccurrence _displayOccurrence(
    PositionedOccurrence item,
    TimelineGeometry geometry,
  ) {
    final preview = _activeResizePreviewOccurrence;
    if (preview == null || preview.instanceId != item.occurrence.instanceId) {
      return item;
    }
    final left = geometry.positionOf(preview.start);
    final width = math.max(
      preview.duration.inMinutes * geometry.pixelsPerMinute,
      1.0,
    );
    return item.copyWith(occurrence: preview, left: left, width: width);
  }

  Duration _defaultDurationForMode(CalendarViewMode mode) {
    switch (mode) {
      case CalendarViewMode.hours:
        return const Duration(minutes: 45);
      case CalendarViewMode.day:
        return const Duration(hours: 1);
      case CalendarViewMode.week:
        return const Duration(hours: 3);
      case CalendarViewMode.month:
        return const Duration(days: 1);
      case CalendarViewMode.year:
        return const Duration(days: 7);
    }
  }

  DateTime _creationStartForOffset({
    required TimelineGeometry geometry,
    required double offset,
  }) {
    final clampedOffset = math.max(0.0, offset);
    final minutes = (clampedOffset / geometry.pixelsPerMinute).floor();
    final slotMinutes = geometry.slot.inMinutes;
    final slotStartMinutes = (minutes / slotMinutes).floor() * slotMinutes;
    return geometry.start.add(Duration(minutes: slotStartMinutes));
  }

  List<PositionedOccurrence> _layoutOccurrences(
    List<CalendarOccurrence> occurrences,
    TimelineGeometry geometry,
  ) {
    final previousResolvedLanes = Map<String, int>.from(
      _resolvedLanesByInstance,
    );
    final sortedOccurrences = [...occurrences]
      ..sort((a, b) {
        final byStart = a.start.compareTo(b.start);
        if (byStart != 0) {
          return byStart;
        }
        final byEnd = a.end.compareTo(b.end);
        if (byEnd != 0) {
          return byEnd;
        }
        final aPreferredLane =
            a.task.laneIndex ?? _resolvedLanesByInstance[a.instanceId] ?? 0;
        final bPreferredLane =
            b.task.laneIndex ?? _resolvedLanesByInstance[b.instanceId] ?? 0;
        final byPreferredLane = aPreferredLane.compareTo(bPreferredLane);
        if (byPreferredLane != 0) {
          return byPreferredLane;
        }
        return a.instanceId.compareTo(b.instanceId);
      });
    final laneEnds = <DateTime>[];
    final positioned = <PositionedOccurrence>[];
    final lastIndexByLane = <int, int>{};
    final nextResolvedLanes = <String, int>{};
    for (final occurrence in sortedOccurrences) {
      final preferredLaneFromTask = occurrence.task.laneIndex;
      final preferredLaneFromCache =
          _resolvedLanesByInstance[occurrence.instanceId];
      final hasPreferredLane =
          preferredLaneFromTask != null || preferredLaneFromCache != null;
      final preferredLane =
          preferredLaneFromTask ?? preferredLaneFromCache ?? 0;
      var lane = math.max(0, preferredLane);
      while (laneEnds.length <= lane) {
        laneEnds.add(geometry.start);
      }
      if (!hasPreferredLane) {
        for (; lane < laneEnds.length; lane++) {
          if (!occurrence.start.isBefore(laneEnds[lane])) {
            break;
          }
        }
      }
      if (lane == laneEnds.length) {
        laneEnds.add(occurrence.end);
      } else {
        laneEnds[lane] = occurrence.end;
      }
      nextResolvedLanes[occurrence.instanceId] = lane;
      final left = geometry.positionOf(occurrence.start);
      final width = geometry.minimumWidthForDuration(occurrence.duration);

      final previousIndex = lastIndexByLane[lane];
      if (previousIndex != null) {
        final previous = positioned[previousIndex];
        final maxPreviousWidth = math.max(0.0, left - previous.left);
        if (previous.width > maxPreviousWidth) {
          positioned[previousIndex] = previous.copyWith(
            width: maxPreviousWidth,
          );
        }
      }

      positioned.add(
        PositionedOccurrence(
          occurrence: occurrence,
          lane: lane,
          left: left,
          width: math.min(width, geometry.width - left),
        ),
      );
      lastIndexByLane[lane] = positioned.length - 1;
    }
    _resolvedLanesByInstance.addAll(nextResolvedLanes);
    if (_isVerticalTimeline) {
      final changed = <String>[];
      for (final occurrence in sortedOccurrences) {
        final previousLane = previousResolvedLanes[occurrence.instanceId];
        final nextLane = nextResolvedLanes[occurrence.instanceId];
        if (previousLane != null &&
            nextLane != null &&
            previousLane != nextLane) {
          changed.add(
            '${occurrence.instanceId}|${occurrence.task.title}|'
            'start=${occurrence.start.toIso8601String()}|'
            'lane:$previousLane->$nextLane',
          );
        }
      }
      if (changed.isNotEmpty) {
        debugPrint(
          '[timeline.layout.vertical] '
          'mode=${geometry.mode.name} '
          'changes=${changed.length} '
          'items=${changed.take(10).join(' ; ')}',
        );
      }
    }
    return positioned;
  }

  double _timelineHorizontalScale(
    TimelineGeometry geometry,
    double viewportWidth,
    double zoomLevel,
  ) {
    final zoomScale =
        timelinePixelsPerMinuteForZoomLevel(zoomLevel) /
        geometry.pixelsPerMinute;
    if (viewportWidth <= 0) {
      return zoomScale;
    }
    final fitScale = geometry.width >= viewportWidth
        ? 1.0
        : viewportWidth / geometry.width;
    return fitScale * zoomScale;
  }

  ScrollBehavior _timelineScrollBehavior({required bool scrollEnabled}) {
    return const MaterialScrollBehavior().copyWith(
      scrollbars: false,
      dragDevices: scrollEnabled
          ? PointerDeviceKind.values.toSet()
          : const <PointerDeviceKind>{},
    );
  }

  ScrollPhysics _timelineScrollPhysics({required bool scrollEnabled}) {
    return scrollEnabled
        ? const ClampingScrollPhysics()
        : const NeverScrollableScrollPhysics();
  }

  int _laneForVerticalOffset({
    required double previewTop,
    required double topInset,
    required double rowHeight,
    required double rowGap,
  }) {
    final laneExtent = rowHeight + rowGap;
    return math.max(0, ((previewTop - topInset) / laneExtent).floor());
  }

  bool _isHorizontalOccurrenceHit({
    required Offset localPosition,
    required List<PositionedOccurrence> positionedOccurrences,
    required double horizontalScale,
    required double timelineWidth,
    required double topInset,
    required double rowHeight,
    required double rowGap,
  }) {
    for (final item in positionedOccurrences) {
      final left = item.left * horizontalScale;
      final top = topInset + item.lane * (rowHeight + rowGap);
      final width = math.min(
        item.width * horizontalScale,
        timelineWidth - left,
      );
      final rect = Rect.fromLTWH(left, top, width, rowHeight);
      if (rect.contains(localPosition)) {
        return true;
      }
    }
    return false;
  }

  int _laneForHorizontalOffset({
    required double previewLeft,
    required double laneWidth,
    required double laneGap,
  }) {
    final laneExtent = laneWidth + laneGap;
    return math.max(
      0,
      ((previewLeft - _verticalLaneInset) / laneExtent).floor(),
    );
  }

  bool _isVerticalOccurrenceHit({
    required Offset localPosition,
    required List<PositionedOccurrence> positionedOccurrences,
    required double verticalScale,
    required double laneWidth,
    required double laneGap,
  }) {
    final laneExtent = laneWidth + laneGap;
    for (final item in positionedOccurrences) {
      final left = _verticalLaneInset + item.lane * laneExtent;
      final top = item.left * verticalScale;
      final height = math.max(item.width * verticalScale, 44.0);
      final rect = Rect.fromLTWH(left, top, laneWidth, height);
      if (rect.contains(localPosition)) {
        return true;
      }
    }
    return false;
  }
}
