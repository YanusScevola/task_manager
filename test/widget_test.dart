import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager_app/app/app.dart';
import 'package:task_manager_app/features/calendar/data/preferences/calendar_preferences_store.dart';
import 'package:task_manager_app/features/calendar/data/repositories/calendar_repository_impl.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_occurrence.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_viewport_state.dart';
import 'package:task_manager_app/features/calendar/domain/entities/recurrence_rule.dart';
import 'package:task_manager_app/features/calendar/domain/entities/task_priority.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_repository.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';
import 'package:task_manager_app/features/calendar/presentation/controllers/calendar_controller.dart';
import 'package:task_manager_app/features/calendar/presentation/models/timeline_interaction_models.dart';
import 'package:task_manager_app/features/calendar/presentation/models/timeline_resize_utils.dart';
import 'package:task_manager_app/features/calendar/presentation/widgets/timeline_painters.dart';

void main() {
  testWidgets('calendar screen smoke test', (tester) async {
    final repository = _FakeCalendarRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarRepositoryProvider.overrideWithValue(repository),
          calendarPreferencesStoreProvider.overrideWithValue(
            _FakeCalendarPreferencesStore(anchorDate: repository.anchorDate),
          ),
        ],
        child: const TaskManagerApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Task timeline planner'), findsNothing);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Hours'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Year'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  test('resolveTaskDropCandidate accepts a free lower lane', () {
    final start = _todayAtHour(10);
    final task = _buildTask(
      id: '1',
      title: 'Release planning',
      start: start,
      duration: const Duration(hours: 2),
    );
    final occurrence = CalendarOccurrence(
      instanceId: task.id,
      task: task,
      start: task.startDateTime,
      end: task.endDateTime,
      isRecurringInstance: false,
    );
    final geometry = TimelineGeometry.fromAnchor(
      CalendarViewMode.day,
      start,
      bufferedPageCount: timelineInteractiveBufferedPageCount,
    );

    final candidate = resolveTaskDropCandidate(
      occurrence: occurrence,
      previewLeft: geometry.positionOf(start.add(const Duration(hours: 1))),
      previewTop: 16 + 90,
      width: geometry.minimumWidthForDuration(task.duration),
      horizontalScale: 1,
      geometry: geometry,
      timelineWidth: geometry.width,
      topInset: 16,
      rowHeight: 66,
      rowGap: 12,
      occupiedLanes: [
        OccupiedTaskLane(
          lane: 0,
          start: start,
          end: start.add(const Duration(hours: 2)),
        ),
      ],
    );

    expect(candidate.isValid, isTrue);
    expect(candidate.lane, 1);
    expect(candidate.start, start.add(const Duration(hours: 1)));
    expect(candidate.end, start.add(const Duration(hours: 3)));
  });

  test(
    'resolveTaskDropCandidate stays valid for a long hours task that only partially fits the loaded range',
    () {
      final start = _todayAtHour(10);
      final task = _buildTask(
        id: '1',
        title: 'Long planning block',
        start: start,
        duration: const Duration(hours: 60),
      );
      final occurrence = CalendarOccurrence(
        instanceId: task.id,
        task: task,
        start: task.startDateTime,
        end: task.endDateTime,
        isRecurringInstance: false,
      );
      final geometry = TimelineGeometry.fromAnchor(
        CalendarViewMode.hours,
        start,
        bufferedPageCount: timelineInteractiveBufferedPageCount,
      );

      final candidate = resolveTaskDropCandidate(
        occurrence: occurrence,
        previewLeft: geometry.positionOf(
          start.add(const Duration(minutes: 15)),
        ),
        previewTop: 16,
        width: geometry.minimumWidthForDuration(task.duration),
        horizontalScale: 1,
        geometry: geometry,
        timelineWidth: geometry.width,
        topInset: 16,
        rowHeight: 66,
        rowGap: 12,
        occupiedLanes: const [],
      );

      expect(candidate.isValid, isTrue);
      expect(candidate.invalidReason, isNull);
    },
  );

  test('resize sensitivity matches week for month and year', () {
    expect(resizeDragSensitivityForMode(CalendarViewMode.hours), 1);
    expect(resizeDragSensitivityForMode(CalendarViewMode.day), 1);
    expect(resizeDragSensitivityForMode(CalendarViewMode.week), 1);
    expect(
      resizeDragSensitivityForMode(CalendarViewMode.month),
      resizeDragSensitivityForMode(CalendarViewMode.week),
    );
    expect(
      resizeDragSensitivityForMode(CalendarViewMode.year),
      resizeDragSensitivityForMode(CalendarViewMode.week),
    );
  });

  test('zoom boundaries switch view mode at slider markers', () {
    expect(calendarViewModeForZoomLevel(0.79), CalendarViewMode.hours);
    expect(calendarViewModeForZoomLevel(0.8), CalendarViewMode.day);
    expect(calendarViewModeForZoomLevel(1.59), CalendarViewMode.day);
    expect(calendarViewModeForZoomLevel(1.6), CalendarViewMode.week);
    expect(calendarViewModeForZoomLevel(2.39), CalendarViewMode.week);
    expect(calendarViewModeForZoomLevel(2.4), CalendarViewMode.month);
    expect(calendarViewModeForZoomLevel(3.19), CalendarViewMode.month);
    expect(calendarViewModeForZoomLevel(3.2), CalendarViewMode.year);
  });

  test('resize snap step matches month and year contracts', () {
    expect(
      resizeSnapStepForMode(CalendarViewMode.week),
      const Duration(hours: 1),
    );
    expect(
      resizeSnapStepForMode(CalendarViewMode.month),
      const Duration(hours: 2),
    );
    expect(
      resizeSnapStepForMode(CalendarViewMode.year),
      const Duration(days: 1),
    );
  });

  testWidgets('dropping task on an occupied lane does not save', (
    tester,
  ) async {
    final repository = _FakeCalendarRepository(
      tasks: [
        _buildTask(
          id: '1',
          title: 'Release planning',
          start: _currentHour(),
          duration: const Duration(hours: 2),
        ),
        _buildTask(
          id: '2',
          title: 'Design review',
          start: _currentHour(),
          duration: const Duration(hours: 2),
        ),
      ],
    );
    addTearDown(repository.dispose);

    await _pumpCalendarScreen(
      tester,
      repository: repository,
      viewMode: CalendarViewMode.day,
    );

    await _dragWithMouse(
      tester,
      find.text('Release planning').first,
      const Offset(10, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.savedTasks, isEmpty);
  });

  testWidgets('dropping task to another lane saves lane change', (
    tester,
  ) async {
    final repository = _FakeCalendarRepository(
      tasks: [
        _buildTask(
          id: '1',
          title: 'Release planning',
          start: _currentHour(),
          duration: const Duration(hours: 2),
        ),
      ],
    );
    addTearDown(repository.dispose);

    await _pumpCalendarScreen(
      tester,
      repository: repository,
      viewMode: CalendarViewMode.day,
    );

    await _dragWithMouse(
      tester,
      find.text('Release planning').first,
      const Offset(0, 80),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.savedTasks, hasLength(1));
    expect(
      repository.savedTasks.single.startDateTime,
      repository.initialTasks.first.startDateTime,
    );
    expect(
      repository.savedTasks.single.endDateTime,
      repository.initialTasks.first.endDateTime,
    );
    expect(repository.savedTasks.single.laneIndex, 1);
  });

  testWidgets('tapping a task still opens the editor dialog', (tester) async {
    final repository = _FakeCalendarRepository();
    addTearDown(repository.dispose);

    await _pumpCalendarScreen(
      tester,
      repository: repository,
      viewMode: CalendarViewMode.day,
    );

    await tester.tap(find.text('Release planning').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Edit task'), findsOneWidget);
  });

  test('primary header row stays sticky until the next segment', () {
    final geometry = TimelineGeometry.fromAnchor(
      CalendarViewMode.year,
      DateTime(2000, 3, 24),
      bufferedPageCount: timelineInteractiveBufferedPageCount,
    );

    final initialLayouts = stickyPrimaryHeaderLayouts(
      geometry: geometry,
      horizontalScale: 1,
      scrollOffset: 0,
      viewportWidth: 500,
    );
    expect(initialLayouts.first.label, 'January 1994');
    expect(initialLayouts.first.left, 0);

    final withinJanuaryLayouts = stickyPrimaryHeaderLayouts(
      geometry: geometry,
      horizontalScale: 1,
      scrollOffset: 150,
      viewportWidth: 500,
    );
    expect(withinJanuaryLayouts.first.label, 'January 1994');
    expect(withinJanuaryLayouts.first.left, 0);
    expect(withinJanuaryLayouts.first.width, closeTo(229.44, 0.5));
    expect(withinJanuaryLayouts[1].label, 'February 1994');
    expect(withinJanuaryLayouts[1].left, closeTo(229.44, 0.5));

    final withinFebruaryLayouts = stickyPrimaryHeaderLayouts(
      geometry: geometry,
      horizontalScale: 1,
      scrollOffset: 400,
      viewportWidth: 500,
    );
    expect(withinFebruaryLayouts.first.label, 'February 1994');
    expect(withinFebruaryLayouts.first.left, 0);
    expect(withinFebruaryLayouts.first.width, closeTo(322.16, 0.5));
  });

  test('controller shifts anchor by buffered pages for repagination', () async {
    final repository = _FakeCalendarRepository();
    final controller = CalendarController(
      repository: repository,
      preferencesStore: _FakeCalendarPreferencesStore(
        viewMode: CalendarViewMode.day,
        anchorDate: DateTime(2026, 3, 24),
        horizontalOffset: TimelineGeometry.fromAnchor(
          CalendarViewMode.day,
          DateTime(2026, 3, 24),
          bufferedPageCount: timelineInteractiveBufferedPageCount,
        ).currentPageStartOffset,
      ),
    );
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);

    controller.shiftAnchorByPages(1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 25));
    expect(controller.state.pages, hasLength(17));

    controller.shiftAnchorByPages(1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 26));
    expect(controller.state.pages, hasLength(17));

    controller.shiftAnchorByPages(-1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 25));
    expect(controller.state.pages, hasLength(17));

    controller.shiftAnchorByPages(-1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 24));
    expect(controller.state.pages, hasLength(17));

    await controller.syncVisibleRange();
    expect(repository.lastSyncStart, DateTime(2026, 3, 23));
    expect(repository.lastSyncEnd, DateTime(2026, 3, 26));
  });

  test(
    'scroll-driven cache grows at the edges but not when returning inside cache',
    () async {
      final controller = CalendarController(
        repository: _FakeCalendarRepository(),
        preferencesStore: _FakeCalendarPreferencesStore(
          viewMode: CalendarViewMode.day,
          anchorDate: DateTime(2026, 3, 24),
        ),
      );
      addTearDown(controller.dispose);

      await Future<void>.delayed(Duration.zero);
      final initialPageCount = controller.state.pages.length;

      final rightEdgeUpdate = controller.ensurePageForDate(
        DateTime(2026, 4, 1, 12),
      );
      expect(rightEdgeUpdate.pagesChanged, isTrue);
      expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 24));
      expect(controller.state.pages.length, greaterThan(initialPageCount));
      final rightExpandedPageCount = controller.state.pages.length;

      final returnUpdate = controller.ensurePageForDate(
        DateTime(2026, 3, 24, 12),
      );
      expect(returnUpdate.pagesChanged, isFalse);
      expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 24));
      expect(controller.state.pages, hasLength(rightExpandedPageCount));

      final leftEdgeUpdate = controller.ensurePageForDate(
        DateTime(2026, 3, 17, 12),
      );
      expect(leftEdgeUpdate.pagesChanged, isTrue);
      expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 24));
      expect(
        controller.state.pages.length,
        greaterThan(rightExpandedPageCount),
      );
    },
  );

  test('zoom roundtrip keeps the same viewport focus date', () async {
    final focusDate = DateTime(2026, 3, 27, 15, 30);
    final controller = CalendarController(
      repository: _FakeCalendarRepository(),
      preferencesStore: _FakeCalendarPreferencesStore(
        viewMode: CalendarViewMode.day,
        anchorDate: focusDate,
      ),
    );
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);

    controller.setZoomLevel(4.0, focusDate: focusDate);
    expect(controller.state.viewport.viewMode, CalendarViewMode.year);
    expect(controller.state.viewport.anchorDate, focusDate);
    expect(
      controller.state.pages[controller.state.currentPageIndex].start,
      DateTime(2026),
    );
    expect(
      controller.state.pages[controller.state.currentPageIndex].end,
      DateTime(2027),
    );

    controller.setZoomLevel(1.0, focusDate: focusDate);
    expect(controller.state.viewport.viewMode, CalendarViewMode.day);
    expect(controller.state.viewport.anchorDate, focusDate);
    expect(
      controller.state.pages[controller.state.currentPageIndex].start,
      DateTime(2026, 3, 27),
    );
    expect(
      controller.state.pages[controller.state.currentPageIndex].end,
      DateTime(2026, 3, 28),
    );
  });

  testWidgets('Today keeps the current time centered after zooming to week', (
    tester,
  ) async {
    final repository = _FakeCalendarRepository();
    addTearDown(repository.dispose);
    final container = ProviderContainer(
      overrides: [
        calendarRepositoryProvider.overrideWithValue(repository),
        calendarPreferencesStoreProvider.overrideWithValue(
          _FakeCalendarPreferencesStore(
            viewMode: CalendarViewMode.day,
            anchorDate: repository.anchorDate,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TaskManagerApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Today'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final beforeZoomNow = DateTime.now();
    final centerBeforeZoom = _visibleCenterDate(tester, container);
    expect(
      centerBeforeZoom.difference(beforeZoomNow).abs(),
      lessThan(const Duration(minutes: 1)),
    );

    final sliderRect = tester.getRect(find.byType(Slider));
    await tester.tapAt(
      Offset(sliderRect.left + sliderRect.width * 0.5, sliderRect.center.dy),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      container.read(calendarControllerProvider).viewport.viewMode,
      CalendarViewMode.week,
    );

    final afterZoomNow = DateTime.now();
    final centerAfterZoom = _visibleCenterDate(tester, container);
    expect(
      centerAfterZoom.difference(afterZoomNow).abs(),
      lessThan(const Duration(minutes: 1)),
    );
  });
}

class _FakeCalendarPreferencesStore extends CalendarPreferencesStore {
  _FakeCalendarPreferencesStore({
    this.viewMode = CalendarViewMode.week,
    DateTime? anchorDate,
    double? horizontalOffset,
  }) : anchorDate = anchorDate ?? DateTime(2026, 3, 24),
       horizontalOffset =
           horizontalOffset ??
           TimelineGeometry.fromAnchor(
             viewMode,
             anchorDate ?? DateTime(2026, 3, 24),
             bufferedPageCount: timelineInteractiveBufferedPageCount,
           ).currentPageStartOffset;

  final CalendarViewMode viewMode;
  final DateTime anchorDate;
  final double horizontalOffset;

  @override
  Future<CalendarViewportState> load() async {
    return CalendarViewportState(
      viewMode: viewMode,
      anchorDate: anchorDate,
      zoomLevel: viewMode.index.toDouble(),
      horizontalOffset: horizontalOffset,
    );
  }

  @override
  Future<void> save(CalendarViewportState state) async {}
}

class _FakeCalendarRepository implements CalendarRepository {
  final _tasksController = StreamController<List<CalendarTask>>.broadcast();
  final _sourcesController =
      StreamController<List<CalendarSyncSource>>.broadcast();
  final List<CalendarTask> initialTasks;
  final List<CalendarTask> savedTasks = [];
  DateTime? lastSyncStart;
  DateTime? lastSyncEnd;
  List<CalendarTask> _tasks;

  _FakeCalendarRepository({List<CalendarTask>? tasks})
    : initialTasks =
          tasks ??
          [
            _buildTask(
              id: '1',
              title: 'Release planning',
              start: _currentHour(),
              duration: const Duration(hours: 2),
            ),
          ],
      _tasks = List<CalendarTask>.from(
        tasks ??
            [
              _buildTask(
                id: '1',
                title: 'Release planning',
                start: _currentHour(),
                duration: const Duration(hours: 2),
              ),
            ],
      ) {
    _emitTasks();
    _sourcesController.add([
      const CalendarSyncSource(
        sourceType: CalendarSourceType.local,
        enabled: true,
        connected: true,
        availability: SyncAvailability.ready,
      ),
    ]);
  }

  @override
  Future<void> deleteTask(CalendarTask task) async {
    _tasks = _tasks.where((item) => item.id != task.id).toList();
    _emitTasks();
  }

  @override
  Future<void> saveTask(CalendarTask task) async {
    savedTasks.add(task);
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index == -1) {
      _tasks = [..._tasks, task];
    } else {
      _tasks = [
        ..._tasks.sublist(0, index),
        task,
        ..._tasks.sublist(index + 1),
      ];
    }
    _emitTasks();
  }

  @override
  Future<void> seedDemoData() async {}

  @override
  Future<void> setSourceEnabled(String sourceName, bool enabled) async {}

  @override
  Future<void> syncRange(DateTime rangeStart, DateTime rangeEnd) async {
    lastSyncStart = rangeStart;
    lastSyncEnd = rangeEnd;
  }

  @override
  Stream<List<CalendarSyncSource>> watchSyncSources() {
    return (() async* {
      yield const [
        CalendarSyncSource(
          sourceType: CalendarSourceType.local,
          enabled: true,
          connected: true,
          availability: SyncAvailability.ready,
        ),
      ];
      yield* _sourcesController.stream;
    })();
  }

  @override
  Stream<List<CalendarTask>> watchTasks() {
    return (() async* {
      yield [..._tasks]
        ..sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
      yield* _tasksController.stream;
    })();
  }

  DateTime get anchorDate => _tasks.first.startDateTime;

  void _emitTasks() {
    _tasksController.add(
      [..._tasks]..sort((a, b) => a.startDateTime.compareTo(b.startDateTime)),
    );
  }

  Future<void> dispose() async {
    await _tasksController.close();
    await _sourcesController.close();
  }
}

Future<void> _pumpCalendarScreen(
  WidgetTester tester, {
  required _FakeCalendarRepository repository,
  CalendarViewMode viewMode = CalendarViewMode.week,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        calendarRepositoryProvider.overrideWithValue(repository),
        calendarPreferencesStoreProvider.overrideWithValue(
          _FakeCalendarPreferencesStore(
            viewMode: viewMode,
            anchorDate: repository.anchorDate,
          ),
        ),
      ],
      child: const TaskManagerApp(),
    ),
  );

  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

CalendarTask _buildTask({
  required String id,
  required String title,
  required DateTime start,
  required Duration duration,
}) {
  return CalendarTask(
    id: id,
    title: title,
    description: 'Roadmap checkpoint',
    startDateTime: start,
    endDateTime: start.add(duration),
    isAllDay: false,
    priority: TaskPriority.high,
    recurrenceRule: RecurrenceRule.none,
    sourceType: CalendarSourceType.local,
    createdAt: start,
    updatedAt: start,
  );
}

DateTime _todayAtHour(int hour) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, hour);
}

DateTime _currentHour() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, now.hour);
}

Future<void> _dragWithMouse(
  WidgetTester tester,
  Finder finder,
  Offset offset,
) async {
  final start = tester.getCenter(finder);
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: start);
  await tester.pump();
  await gesture.down(start);
  await tester.pump();
  await gesture.moveBy(offset);
  await tester.pump();
  await gesture.up();
}

DateTime _visibleCenterDate(WidgetTester tester, ProviderContainer container) {
  final geometry = container.read(timelineGeometryProvider);
  final zoomLevel = container
      .read(calendarControllerProvider)
      .viewport
      .zoomLevel;
  final horizontalScrollViews = tester.widgetList<SingleChildScrollView>(
    find.byWidgetPredicate(
      (widget) =>
          widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal,
    ),
  );
  final controller = horizontalScrollViews.last.controller!;
  final viewportWidth = controller.position.viewportDimension;
  final scale = _timelineHorizontalScaleForTest(
    geometry,
    viewportWidth,
    zoomLevel,
  );
  final centerOffset = controller.offset + viewportWidth / 2;
  final contentOffset = centerOffset.clamp(0.0, geometry.width * scale) / scale;
  return geometry.dateTimeForOffset(contentOffset);
}

double _timelineHorizontalScaleForTest(
  TimelineGeometry geometry,
  double viewportWidth,
  double zoomLevel,
) {
  final zoomScale =
      timelinePixelsPerMinuteForZoomLevel(zoomLevel) / geometry.pixelsPerMinute;
  if (viewportWidth <= 0) {
    return zoomScale;
  }
  final fitScale = geometry.width >= viewportWidth
      ? 1.0
      : viewportWidth / geometry.width;
  return fitScale * zoomScale;
}
