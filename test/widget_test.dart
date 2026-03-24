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

  test('controller shifts anchor by buffered pages for repagination', () async {
    final controller = CalendarController(
      repository: _FakeCalendarRepository(),
      preferencesStore: _FakeCalendarPreferencesStore(
        viewMode: CalendarViewMode.day,
        anchorDate: DateTime(2026, 3, 24),
        horizontalOffset: TimelineGeometry.fromAnchor(
          CalendarViewMode.day,
          DateTime(2026, 3, 24),
        ).currentPageStartOffset,
      ),
    );
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);

    controller.shiftAnchorByPages(1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 25));

    controller.shiftAnchorByPages(1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 26));

    controller.shiftAnchorByPages(-1);
    expect(controller.state.viewport.anchorDate, DateTime(2026, 3, 25));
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
  Future<void> syncRange(DateTime rangeStart, DateTime rangeEnd) async {}

  @override
  Stream<List<CalendarSyncSource>> watchSyncSources() {
    return _sourcesController.stream;
  }

  @override
  Stream<List<CalendarTask>> watchTasks() {
    return _tasksController.stream;
  }
}
