import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
import 'package:task_manager_app/features/calendar/presentation/controllers/calendar_controller.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/sync_sources_sheet.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/task_editor_dialog.dart';

const _headerPrimaryRowHeight = 32.0;
const _headerSecondaryRowHeight = 46.0;
const _headerPrimaryLabelLeftPadding = 8.0;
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
  _TaskDragSession? _activeTaskDrag;
  _TaskDropCandidate? _activeTaskDropCandidate;
  final Map<String, int> _resolvedLanesByInstance = {};
  List<_PositionedOccurrence> _latestVisiblePositioned = const [];
  double _latestHorizontalScale = 1;
  double _latestLeadingInset = 0;
  double _timelineViewportWidth = 0;
  String? _lastViewportDebugSignature;
  String? _lastZoomDebugSignature;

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
    _logViewportDebug(
      phase: 'persist',
      geometry: _latestGeometry,
      focusDate: resolvedFocusDate,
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
    _logZoomDebug(
      phase: 'before',
      requestedZoomLevel: zoomLevel,
      geometry: geometry,
      viewportDimension: viewportDimension,
      bodyOffset: currentBodyOffset,
      headerOffset: currentHeaderOffset,
      horizontalScale: metrics.scale,
      timelineWidth: metrics.timelineWidth,
      focusDate: centerDate,
    );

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
    _latestHorizontalScale = newScale;
    _latestLeadingInset = newInsets.leading;
    final targetOffset =
        newInsets.leading +
        newGeometry.positionOf(centerDate) * newScale -
        viewportDimension / 2;
    _logZoomDebug(
      phase: 'after-controller',
      requestedZoomLevel: newZoomLevel,
      geometry: newGeometry,
      viewportDimension: viewportDimension,
      bodyOffset: currentBodyOffset,
      headerOffset: currentHeaderOffset,
      horizontalScale: newScale,
      timelineWidth: newGeometry.width * newScale,
      focusDate: centerDate,
      targetOffset: targetOffset,
    );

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
      _logZoomDebug(
        phase: 'after-correct',
        requestedZoomLevel: newZoomLevel,
        geometry: newGeometry,
        viewportDimension: viewportDimension,
        bodyOffset: timeAxisController.offset,
        headerOffset: _headerScrollController.hasClients
            ? _headerScrollController.offset
            : 0.0,
        horizontalScale: newScale,
        timelineWidth: newGeometry.width * newScale,
        focusDate: centerDate,
        targetOffset: targetOffset,
      );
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
                    _CalendarTopBar(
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
        _latestHorizontalScale = horizontalScale;
        _latestLeadingInset = 0;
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
                          painter: _HeaderPainter(
                            geometry: geometry,
                            horizontalScale: horizontalScale,
                            now: _now,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: _StickyPrimaryHeaderRow(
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
                                    onTapUp: (details) {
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
                                            painter: _TimelineGridPainter(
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
                                        ...visiblePositioned.map((item) {
                                          final left =
                                              item.left * horizontalScale;
                                          return Positioned(
                                            left: left,
                                            top:
                                                topInset +
                                                item.lane *
                                                    (effectiveRowHeight +
                                                        _rowGap),
                                            width: math.min(
                                              item.width * horizontalScale,
                                              timelineWidth - left,
                                            ),
                                            height: effectiveRowHeight,
                                            child: _TimelineTaskCard(
                                              occurrence: item.occurrence,
                                              axis: Axis.horizontal,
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
                                              onDelete: () =>
                                                  repository.deleteTask(
                                                    item.occurrence.task,
                                                  ),
                                              onMoveStart: () => _startOccurrenceDrag(
                                                item,
                                                left: left,
                                                top:
                                                    topInset +
                                                    item.lane *
                                                        (effectiveRowHeight +
                                                            _rowGap),
                                                width: math.min(
                                                  item.width * horizontalScale,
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
                                              onResizeBegin: () {
                                                _cancelOccurrenceDrag();
                                                _activeResizeOccurrence =
                                                    item.occurrence;
                                              },
                                              onResizeStart: (dx) =>
                                                  _resizeOccurrence(
                                                    _activeResizeOccurrence ??
                                                        item.occurrence,
                                                    geometry,
                                                    dx,
                                                    repository,
                                                    resizeStart: true,
                                                    horizontalScale:
                                                        horizontalScale,
                                                  ),
                                              onResizeEnd: (dx) =>
                                                  _resizeOccurrence(
                                                    _activeResizeOccurrence ??
                                                        item.occurrence,
                                                    geometry,
                                                    dx,
                                                    repository,
                                                    resizeStart: false,
                                                    horizontalScale:
                                                        horizontalScale,
                                                  ),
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
                                                child: _TimelineTaskCard(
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
    List<_PositionedOccurrence> visiblePositioned,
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
        _latestHorizontalScale = verticalScale;
        _latestLeadingInset = 0;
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
                      painter: _VerticalHeaderPainter(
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
                        child: Scrollbar(
                          controller: _bodyVerticalController,
                          notificationPredicate: (notification) =>
                              notification.metrics.axis == Axis.vertical,
                          thumbVisibility: _initialViewportApplied,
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
                                onTapUp: (details) {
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
                                        painter: _VerticalTimelineGridPainter(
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
                                    ...visiblePositioned.map((item) {
                                      final top = item.left * verticalScale;
                                      final left =
                                          _verticalLaneInset +
                                          item.lane * laneExtent;
                                      return Positioned(
                                        left: left,
                                        top: top,
                                        width: _verticalLaneWidth,
                                        height: math.max(
                                          item.width * verticalScale,
                                          44,
                                        ),
                                        child: _TimelineTaskCard(
                                          occurrence: item.occurrence,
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
                                                height: math.max(
                                                  item.width * verticalScale,
                                                  44,
                                                ),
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
                                          onResizeBegin: () {
                                            _cancelOccurrenceDrag();
                                            _activeResizeOccurrence =
                                                item.occurrence;
                                          },
                                          onResizeStart: (delta) =>
                                              _resizeOccurrence(
                                                _activeResizeOccurrence ??
                                                    item.occurrence,
                                                geometry,
                                                delta,
                                                repository,
                                                resizeStart: true,
                                                horizontalScale: verticalScale,
                                              ),
                                          onResizeEnd: (delta) =>
                                              _resizeOccurrence(
                                                _activeResizeOccurrence ??
                                                    item.occurrence,
                                                geometry,
                                                delta,
                                                repository,
                                                resizeStart: false,
                                                horizontalScale: verticalScale,
                                              ),
                                        ),
                                      );
                                    }),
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
      _logViewportDebug(
        phase: 'restore',
        geometry: geometry,
        focusDate: focusDate,
        targetOffset: targetOffset,
      );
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
    final start = geometry.snap(
      geometry.dateTimeForOffset(tapDx / horizontalScale),
    );
    final end = start.add(_defaultDurationForMode(geometry.mode));
    final lane = _laneForVerticalOffset(
      previewTop: tapDy,
      topInset: topInset,
      rowHeight: rowHeight,
      rowGap: rowGap,
    );
    final result = await showTaskEditorDialog(context, start: start, end: end);
    if (result?.intent == TaskEditorIntent.save && result?.task != null) {
      await repository.saveTask(result!.task!.copyWith(laneIndex: lane));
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
    final start = geometry.snap(
      geometry.dateTimeForOffset(math.max(0, tapDy) / verticalScale),
    );
    final end = start.add(_defaultDurationForMode(geometry.mode));
    final lane = _laneForHorizontalOffset(
      previewLeft: tapDx,
      laneWidth: laneWidth,
      laneGap: laneGap,
    );
    final result = await showTaskEditorDialog(context, start: start, end: end);
    if (result?.intent == TaskEditorIntent.save && result?.task != null) {
      await repository.saveTask(result!.task!.copyWith(laneIndex: lane));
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
    _PositionedOccurrence occurrence, {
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
    required List<_PositionedOccurrence> positionedOccurrences,
  }) {
    final session = _TaskDragSession(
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
    required List<_PositionedOccurrence> positionedOccurrences,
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

  _TaskDropCandidate _buildTaskDropCandidate(
    _TaskDragSession session, {
    required double horizontalScale,
    required TimelineGeometry geometry,
    required double timelineWidth,
    required double topInset,
    required double rowHeight,
    required double rowGap,
    required List<_PositionedOccurrence> positionedOccurrences,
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
    _PositionedOccurrence? renderedCollision;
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
    return _TaskDropCandidate(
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
    required List<_PositionedOccurrence> positionedOccurrences,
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
    double dx,
    CalendarRepository repository, {
    required bool resizeStart,
    required double horizontalScale,
  }) async {
    final delta = geometry.deltaForPixels(
      dx / horizontalScale / resizeDragSensitivityForMode(geometry.mode),
    );
    DateTime nextStart = occurrence.start;
    DateTime nextEnd = occurrence.end;
    if (resizeStart) {
      nextStart = _snapResizeDateTime(
        geometry: geometry,
        dateTime: occurrence.start.add(delta),
      );
      if (!nextStart.isBefore(nextEnd)) {
        nextStart = _minimumResizeStart(nextEnd, geometry.mode);
      }
    } else {
      nextEnd = _snapResizeDateTime(
        geometry: geometry,
        dateTime: occurrence.end.add(delta),
      );
      if (!nextEnd.isAfter(nextStart)) {
        nextEnd = _minimumResizeEnd(nextStart, geometry.mode);
      }
    }
    await repository.saveTask(
      occurrence.task.copyWith(
        startDateTime: nextStart,
        endDateTime: nextEnd,
        updatedAt: DateTime.now(),
      ),
    );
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

  List<_PositionedOccurrence> _layoutOccurrences(
    List<CalendarOccurrence> occurrences,
    TimelineGeometry geometry,
  ) {
    final laneEnds = <DateTime>[];
    final positioned = <_PositionedOccurrence>[];
    final lastIndexByLane = <int, int>{};
    final nextResolvedLanes = <String, int>{};
    for (final occurrence in occurrences) {
      final preferredLane =
          occurrence.task.laneIndex ??
          _resolvedLanesByInstance[occurrence.instanceId] ??
          0;
      var lane = math.max(0, preferredLane);
      while (laneEnds.length <= lane) {
        laneEnds.add(geometry.start);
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
        _PositionedOccurrence(
          occurrence: occurrence,
          lane: lane,
          left: left,
          width: math.min(width, geometry.width - left),
        ),
      );
      lastIndexByLane[lane] = positioned.length - 1;
    }
    _resolvedLanesByInstance
      ..clear()
      ..addAll(nextResolvedLanes);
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

  String _formatLogDateTime(DateTime value) {
    final local = value.toLocal();
    String two(int part) => part.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  String _formatLogDouble(double value, [int fractionDigits = 2]) {
    return value.toStringAsFixed(fractionDigits);
  }

  void _logZoomDebug({
    required String phase,
    required double requestedZoomLevel,
    required TimelineGeometry geometry,
    required double viewportDimension,
    required double bodyOffset,
    required double headerOffset,
    required double horizontalScale,
    required double timelineWidth,
    required DateTime focusDate,
    double? targetOffset,
  }) {
    if (!kDebugMode) {
      return;
    }
    final viewport = ref.read(calendarControllerProvider).viewport;
    final focusViewportDx =
        geometry.positionOf(focusDate) * horizontalScale - bodyOffset;
    final nowViewportDx =
        (_now.isAfter(geometry.start) && _now.isBefore(geometry.end))
        ? geometry.positionOf(_now) * horizontalScale - bodyOffset
        : null;
    final currentPage = geometry.currentPage;
    final focusSignature = _formatLogDateTime(focusDate);
    final anchorSignature = _formatLogDateTime(viewport.anchorDate);
    final signature = [
      phase,
      geometry.mode.name,
      _formatLogDouble(requestedZoomLevel, 3),
      _formatLogDouble(viewportDimension, 1),
      _formatLogDouble(bodyOffset, 1),
      _formatLogDouble(headerOffset, 1),
      _formatLogDouble(horizontalScale, 4),
      _formatLogDouble(timelineWidth, 1),
      focusSignature,
      anchorSignature,
      _formatLogDateTime(currentPage.start),
      _formatLogDateTime(currentPage.end),
      if (targetOffset != null) _formatLogDouble(targetOffset, 1),
    ].join('|');
    if (_lastZoomDebugSignature == signature) {
      return;
    }
    _lastZoomDebugSignature = signature;
    debugPrint(
      '[timeline.zoom.$phase] '
      'mode=${geometry.mode.name} '
      'requested=${_formatLogDouble(requestedZoomLevel, 3)} '
      'savedZoom=${_formatLogDouble(viewport.zoomLevel, 3)} '
      'viewport=${_formatLogDouble(viewportDimension, 1)} '
      'bodyOffset=${_formatLogDouble(bodyOffset, 1)} '
      'headerOffset=${_formatLogDouble(headerOffset, 1)} '
      'scale=${_formatLogDouble(horizontalScale, 4)} '
      'timelineWidth=${_formatLogDouble(timelineWidth, 1)} '
      'anchor=${_formatLogDateTime(viewport.anchorDate)} '
      'focus=${_formatLogDateTime(focusDate)} '
      'focusDx=${_formatLogDouble(focusViewportDx, 1)} '
      '${nowViewportDx == null ? 'nowDx=out' : 'nowDx=${_formatLogDouble(nowViewportDx, 1)} '}'
      'page=${_formatLogDateTime(currentPage.start)} -> ${_formatLogDateTime(currentPage.end)}'
      '${targetOffset == null ? '' : ' targetOffset=${_formatLogDouble(targetOffset, 1)}'}',
    );
  }

  void _logViewportDebug({
    required String phase,
    required TimelineGeometry? geometry,
    required DateTime? focusDate,
    double? targetOffset,
  }) {
    if (!kDebugMode ||
        geometry == null ||
        !_bodyHorizontalController.hasClients) {
      return;
    }
    final viewport = ref.read(calendarControllerProvider).viewport;
    final viewportDimension =
        _bodyHorizontalController.position.viewportDimension;
    final bodyOffset = _bodyHorizontalController.offset;
    final headerOffset = _headerScrollController.hasClients
        ? _headerScrollController.offset
        : 0.0;
    final effectiveFocusDate = focusDate ?? viewport.anchorDate;
    final metrics = _resolveHorizontalMetrics(geometry);
    final scale = metrics?.scale ?? _latestHorizontalScale;
    final leading = metrics?.leading ?? _latestLeadingInset;
    final focusDx =
        leading + geometry.positionOf(effectiveFocusDate) * scale - bodyOffset;
    final nowDx = (_now.isAfter(geometry.start) && _now.isBefore(geometry.end))
        ? leading + geometry.positionOf(_now) * scale - bodyOffset
        : null;
    final focusSignature = _formatLogDateTime(effectiveFocusDate);
    final anchorSignature = _formatLogDateTime(viewport.anchorDate);
    final signature = [
      phase,
      geometry.mode.name,
      anchorSignature,
      focusSignature,
      _formatLogDouble(bodyOffset, 0),
      _formatLogDouble(viewportDimension, 0),
      if (targetOffset != null) _formatLogDouble(targetOffset, 1),
    ].join('|');
    if (_lastViewportDebugSignature == signature) {
      return;
    }
    _lastViewportDebugSignature = signature;
    debugPrint(
      '[timeline.viewport.$phase] '
      'mode=${geometry.mode.name} '
      'zoom=${_formatLogDouble(viewport.zoomLevel, 3)} '
      'anchor=${_formatLogDateTime(viewport.anchorDate)} '
      'focus=${_formatLogDateTime(effectiveFocusDate)} '
      'viewport=${_formatLogDouble(viewportDimension, 1)} '
      'bodyOffset=${_formatLogDouble(bodyOffset, 1)} '
      'headerOffset=${_formatLogDouble(headerOffset, 1)} '
      'focusDx=${_formatLogDouble(focusDx, 1)} '
      '${nowDx == null ? 'nowDx=out' : 'nowDx=${_formatLogDouble(nowDx, 1)} '}'
      '${targetOffset == null ? '' : 'targetOffset=${_formatLogDouble(targetOffset, 1)} '}'
      'page=${_formatLogDateTime(geometry.currentPage.start)} -> ${_formatLogDateTime(geometry.currentPage.end)}',
    );
  }

  int _laneForVerticalOffset({
    required double previewTop,
    required double topInset,
    required double rowHeight,
    required double rowGap,
  }) {
    final laneExtent = rowHeight + rowGap;
    return math.max(
      0,
      ((previewTop - topInset + rowHeight / 2) / laneExtent).floor(),
    );
  }

  int _laneForHorizontalOffset({
    required double previewLeft,
    required double laneWidth,
    required double laneGap,
  }) {
    final laneExtent = laneWidth + laneGap;
    return math.max(
      0,
      ((previewLeft - _verticalLaneInset + laneWidth / 2) / laneExtent).floor(),
    );
  }
}

class _CalendarTopBar extends StatelessWidget {
  const _CalendarTopBar({
    required this.selectedMode,
    required this.zoomLevel,
    required this.syncInProgress,
    required this.onToday,
    required this.onZoomChanged,
    required this.onSourcesTap,
  });

  final CalendarViewMode selectedMode;
  final double zoomLevel;
  final bool syncInProgress;
  final VoidCallback onToday;
  final ValueChanged<double> onZoomChanged;
  final VoidCallback onSourcesTap;

  @override
  Widget build(BuildContext context) {
    final sliderCard = Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ViewModeScale(selectedMode: selectedMode),
            _ViewModeSlider(
              selectedMode: selectedMode,
              zoomLevel: zoomLevel,
              onChanged: onZoomChanged,
            ),
          ],
        ),
      ),
    );
    final actionButtons = IntrinsicWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.tonalIcon(
            onPressed: onSourcesTap,
            icon: syncInProgress
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.settings_outlined),
            label: const Text('Settings'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(onPressed: onToday, child: const Text('Today')),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isPhoneLayout = constraints.maxWidth < 640;

          if (isPhoneLayout) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  decoration: BoxDecoration(
                    color: AppTheme.panel,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ViewModeScale(selectedMode: selectedMode),
                      _ViewModeSlider(
                        selectedMode: selectedMode,
                        zoomLevel: zoomLevel,
                        onChanged: onZoomChanged,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: actionButtons),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [sliderCard, const SizedBox(width: 12), actionButtons],
          );
        },
      ),
    );
  }
}

class _ViewModeSlider extends StatelessWidget {
  const _ViewModeSlider({
    required this.selectedMode,
    required this.zoomLevel,
    required this.onChanged,
  });

  final CalendarViewMode selectedMode;
  final double zoomLevel;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: zoomLevel,
              min: 0,
              max: (CalendarViewMode.values.length - 1).toDouble(),
              divisions: 480,
              label: selectedMode.label,
              onChanged: onChanged,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (
                      var index = 0;
                      index < CalendarViewMode.values.length;
                      index++
                    )
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: const _ViewModeBoundaryMarker(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewModeScale extends StatelessWidget {
  const _ViewModeScale({required this.selectedMode});

  final CalendarViewMode selectedMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: _ViewModeScaleLabels(selectedMode: selectedMode),
    );
  }
}

class _ViewModeScaleLabels extends StatelessWidget {
  const _ViewModeScaleLabels({required this.selectedMode});

  final CalendarViewMode selectedMode;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final mode in CalendarViewMode.values)
          Expanded(
            child: Text(
              mode.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: mode == selectedMode
                    ? AppTheme.textPrimary
                    : AppTheme.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

class _ViewModeBoundaryMarker extends StatelessWidget {
  const _ViewModeBoundaryMarker();

  @override
  Widget build(BuildContext context) {
    final sliderTheme = SliderTheme.of(context);
    final markerColor =
        sliderTheme.inactiveTrackColor ??
        sliderTheme.activeTrackColor ??
        AppTheme.border.withValues(alpha: 0.95);

    return Container(
      width: 2,
      height: 16,
      decoration: BoxDecoration(
        color: markerColor,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

@visibleForTesting
double resizeDragSensitivityForMode(CalendarViewMode mode) {
  switch (mode) {
    case CalendarViewMode.hours:
    case CalendarViewMode.day:
    case CalendarViewMode.week:
    case CalendarViewMode.month:
    case CalendarViewMode.year:
      return 1;
  }
}

@visibleForTesting
Duration resizeSnapStepForMode(CalendarViewMode mode) {
  return timelineTaskSnapStepForMode(mode);
}

DateTime _snapResizeDateTime({
  required TimelineGeometry geometry,
  required DateTime dateTime,
}) {
  final step = resizeSnapStepForMode(geometry.mode);
  final minutes = dateTime.difference(geometry.start).inMinutes;
  final snappedMinutes = (minutes / step.inMinutes).round() * step.inMinutes;
  return geometry.start.add(Duration(minutes: snappedMinutes));
}

DateTime _minimumResizeStart(DateTime nextEnd, CalendarViewMode mode) {
  return nextEnd.subtract(resizeSnapStepForMode(mode));
}

DateTime _minimumResizeEnd(DateTime nextStart, CalendarViewMode mode) {
  return nextStart.add(resizeSnapStepForMode(mode));
}

class _HeaderPainter extends CustomPainter {
  const _HeaderPainter({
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
      ..strokeWidth = 1;
    final secondaryPaint = Paint()
      ..color = AppTheme.grid
      ..strokeWidth = 1;
    final secondaryText = TextPainter(textDirection: TextDirection.ltr);

    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.panel);

    for (final segment in geometry.secondarySegments) {
      final dx = geometry.positionOf(segment.start) * horizontalScale;
      canvas.drawLine(
        Offset(dx, _headerPrimaryRowHeight),
        Offset(dx, size.height),
        secondaryPaint,
      );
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
  bool shouldRepaint(covariant _HeaderPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.horizontalScale != horizontalScale ||
        oldDelegate.now != now;
  }
}

class _StickyPrimaryHeaderRow extends StatelessWidget {
  const _StickyPrimaryHeaderRow({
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
          final scrollOffset = scrollController.hasClients
              ? scrollController.offset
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

@visibleForTesting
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

@visibleForTesting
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

class _TimelineGridPainter extends CustomPainter {
  const _TimelineGridPainter({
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
      ..strokeWidth = 1;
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

    for (final segment in geometry.secondarySegments) {
      final dx = geometry.positionOf(segment.start) * horizontalScale;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), secondaryPaint);
    }

    for (final segment in geometry.primarySegments) {
      final dx = geometry.positionOf(segment.start) * horizontalScale;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), primaryPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TimelineGridPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.laneCount != laneCount ||
        oldDelegate.topInset != topInset ||
        oldDelegate.rowHeight != rowHeight ||
        oldDelegate.rowGap != rowGap ||
        oldDelegate.horizontalScale != horizontalScale;
  }
}

class _VerticalHeaderPainter extends CustomPainter {
  const _VerticalHeaderPainter({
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
      ..strokeWidth = 1;
    final secondaryPaint = Paint()
      ..color = AppTheme.grid
      ..strokeWidth = 1;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.panel);

    for (final segment in geometry.secondarySegments) {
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
  bool shouldRepaint(covariant _VerticalHeaderPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.verticalScale != verticalScale ||
        oldDelegate.now != now;
  }
}

class _VerticalTimelineGridPainter extends CustomPainter {
  const _VerticalTimelineGridPainter({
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
      ..strokeWidth = 1;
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

    for (final segment in geometry.secondarySegments) {
      final dy = geometry.positionOf(segment.start) * verticalScale;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), secondaryPaint);
    }

    for (final segment in geometry.primarySegments) {
      final dy = geometry.positionOf(segment.start) * verticalScale;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), primaryPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalTimelineGridPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.laneCount != laneCount ||
        oldDelegate.verticalScale != verticalScale ||
        oldDelegate.laneWidth != laneWidth ||
        oldDelegate.laneGap != laneGap ||
        oldDelegate.laneInset != laneInset;
  }
}

class _TimelineTaskCard extends StatefulWidget {
  const _TimelineTaskCard({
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
  final bool isPreview;
  final bool isDragging;

  @override
  State<_TimelineTaskCard> createState() => _TimelineTaskCardState();
}

class _TimelineTaskCardState extends State<_TimelineTaskCard> {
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
                            mainAxisAlignment: MainAxisAlignment.center,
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
                  child: _ResizeHandle(
                    onDragStart: widget.onResizeBegin,
                    onDrag: widget.onResizeStart,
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
                  child: _ResizeHandle(
                    onDragStart: widget.onResizeBegin,
                    onDrag: widget.onResizeEnd,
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

class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({
    required this.onDragStart,
    required this.onDrag,
    required this.alignment,
    required this.axis,
  });

  final VoidCallback onDragStart;
  final ValueChanged<double> onDrag;
  final Alignment alignment;
  final Axis axis;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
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
            ? (_) => _accumulated = 0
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
            ? (_) => _accumulated = 0
            : null,
        child: SizedBox(
          width: widget.axis == Axis.horizontal ? 16 : double.infinity,
          height: widget.axis == Axis.vertical ? 16 : double.infinity,
          child: Align(alignment: widget.alignment, child: const _ResizeGrip()),
        ),
      ),
    );
  }
}

class _ResizeGrip extends StatelessWidget {
  const _ResizeGrip();

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.28,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.textSecondary,
          borderRadius: BorderRadius.circular(999),
        ),
        child: SizedBox(
          width: 3,
          height: 18,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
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

@visibleForTesting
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

@visibleForTesting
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

@visibleForTesting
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

@visibleForTesting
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
  required List<OccupiedTaskLane> occupiedLanes,
}) {
  final laneExtent = laneWidth + laneGap;
  final hoveredLane = math.max(
    0,
    ((previewLeft - _verticalLaneInset + laneWidth / 2) / laneExtent).floor(),
  );
  final candidateLeft = _verticalLaneInset + hoveredLane * laneExtent;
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

class _PositionedOccurrence {
  const _PositionedOccurrence({
    required this.occurrence,
    required this.lane,
    required this.left,
    required this.width,
  });

  final CalendarOccurrence occurrence;
  final int lane;
  final double left;
  final double width;

  _PositionedOccurrence copyWith({
    CalendarOccurrence? occurrence,
    int? lane,
    double? left,
    double? width,
  }) {
    return _PositionedOccurrence(
      occurrence: occurrence ?? this.occurrence,
      lane: lane ?? this.lane,
      left: left ?? this.left,
      width: width ?? this.width,
    );
  }
}

class _TaskDragSession {
  const _TaskDragSession({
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

  _TaskDragSession copyWith({double? previewLeft, double? previewTop}) {
    return _TaskDragSession(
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

class _TaskDropCandidate {
  const _TaskDropCandidate({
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
