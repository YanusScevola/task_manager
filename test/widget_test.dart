import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager_app/app/app.dart';
import 'package:task_manager_app/features/calendar/data/preferences/calendar_preferences_store.dart';
import 'package:task_manager_app/features/calendar/data/repositories/calendar_repository_impl.dart';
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
import 'package:task_manager_app/features/calendar/presentation/screens/calendar_screen.dart';

void main() {
  testWidgets('calendar screen smoke test', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarRepositoryProvider.overrideWithValue(
            _FakeCalendarRepository(),
          ),
          calendarPreferencesStoreProvider.overrideWithValue(
            _FakeCalendarPreferencesStore(),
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
    expect(find.text('Week'), findsOneWidget);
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
    expect(initialLayouts.first.label, 'January 1996');
    expect(initialLayouts.first.left, 0);

    final withinJanuaryLayouts = stickyPrimaryHeaderLayouts(
      geometry: geometry,
      horizontalScale: 1,
      scrollOffset: 150,
      viewportWidth: 500,
    );
    expect(withinJanuaryLayouts.first.label, 'January 1996');
    expect(withinJanuaryLayouts.first.left, 0);
    expect(withinJanuaryLayouts.first.width, closeTo(229.44, 0.5));
    expect(withinJanuaryLayouts[1].label, 'February 1996');
    expect(withinJanuaryLayouts[1].left, closeTo(229.44, 0.5));

    final withinFebruaryLayouts = stickyPrimaryHeaderLayouts(
      geometry: geometry,
      horizontalScale: 1,
      scrollOffset: 400,
      viewportWidth: 500,
    );
    expect(withinFebruaryLayouts.first.label, 'February 1996');
    expect(withinFebruaryLayouts.first.left, 0);
    expect(withinFebruaryLayouts.first.width, closeTo(334.56, 0.5));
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
    expect(controller.state.pages, hasLength(13));

    controller.shiftAnchorByPages(1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 26));
    expect(controller.state.pages, hasLength(13));

    controller.shiftAnchorByPages(-1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 25));
    expect(controller.state.pages, hasLength(13));

    controller.shiftAnchorByPages(-1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 24));
    expect(controller.state.pages, hasLength(13));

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

      final rightEdgeUpdate = controller.ensurePageForDate(
        DateTime(2026, 3, 25, 12),
      );
      expect(rightEdgeUpdate.pagesChanged, isTrue);
      expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 25));
      expect(controller.state.pages, hasLength(13));

      final returnUpdate = controller.ensurePageForDate(
        DateTime(2026, 3, 24, 12),
      );
      expect(returnUpdate.pagesChanged, isFalse);
      expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 24));
      expect(controller.state.pages, hasLength(13));

      final leftEdgeUpdate = controller.ensurePageForDate(
        DateTime(2026, 3, 23, 12),
      );
      expect(leftEdgeUpdate.pagesChanged, isTrue);
      expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 23));
      expect(controller.state.pages, hasLength(17));
    },
  );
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
  DateTime? lastSyncStart;
  DateTime? lastSyncEnd;

  _FakeCalendarRepository() {
    final now = DateTime(2026, 3, 24, 9);
    _tasksController.add([
      CalendarTask(
        id: '1',
        title: 'Release planning',
        description: 'Roadmap checkpoint',
        startDateTime: now,
        endDateTime: now.add(const Duration(hours: 2)),
        isAllDay: false,
        priority: TaskPriority.high,
        recurrenceRule: RecurrenceRule.none,
        sourceType: CalendarSourceType.local,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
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
  Future<void> deleteTask(CalendarTask task) async {}

  @override
  Future<void> saveTask(CalendarTask task) async {}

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
    return _sourcesController.stream;
  }

  @override
  Stream<List<CalendarTask>> watchTasks() {
    return _tasksController.stream;
  }
}
