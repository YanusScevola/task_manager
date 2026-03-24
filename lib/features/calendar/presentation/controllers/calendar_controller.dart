import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager_app/features/calendar/data/preferences/calendar_preferences_store.dart';
import 'package:task_manager_app/features/calendar/data/repositories/calendar_repository_impl.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_occurrence.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_viewport_state.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_repository.dart';
import 'package:task_manager_app/features/calendar/domain/services/recurrence_expander.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

class CalendarScreenState {
  const CalendarScreenState({
    required this.viewport,
    required this.ready,
    this.syncInProgress = false,
  });

  final CalendarViewportState viewport;
  final bool ready;
  final bool syncInProgress;

  CalendarScreenState copyWith({
    CalendarViewportState? viewport,
    bool? ready,
    bool? syncInProgress,
  }) {
    return CalendarScreenState(
      viewport: viewport ?? this.viewport,
      ready: ready ?? this.ready,
      syncInProgress: syncInProgress ?? this.syncInProgress,
    );
  }
}

final recurrenceExpanderProvider = Provider(
  (ref) => const RecurrenceExpander(),
);

final calendarControllerProvider =
    StateNotifierProvider<CalendarController, CalendarScreenState>((ref) {
      final controller = CalendarController(
        repository: ref.watch(calendarRepositoryProvider),
        preferencesStore: ref.watch(calendarPreferencesStoreProvider),
      );
      return controller;
    });

final calendarTasksProvider = StreamProvider<List<CalendarTask>>((ref) {
  return ref.watch(calendarRepositoryProvider).watchTasks();
});

final calendarSyncSourcesProvider = StreamProvider((ref) {
  return ref.watch(calendarRepositoryProvider).watchSyncSources();
});

final timelineGeometryProvider = Provider<TimelineGeometry>((ref) {
  final viewMode = ref.watch(
    calendarControllerProvider.select((state) => state.viewport.viewMode),
  );
  final anchorDate = ref.watch(
    calendarControllerProvider.select((state) => state.viewport.anchorDate),
  );
  return TimelineGeometry.fromAnchor(viewMode, anchorDate);
});

final visibleOccurrencesProvider =
    Provider<AsyncValue<List<CalendarOccurrence>>>((ref) {
      final tasks = ref.watch(calendarTasksProvider);
      final geometry = ref.watch(timelineGeometryProvider);
      final expander = ref.watch(recurrenceExpanderProvider);
      return tasks.whenData(
        (items) => expander.expand(
          items,
          rangeStart: geometry.start,
          rangeEnd: geometry.end,
        ),
      );
    });

class CalendarController extends StateNotifier<CalendarScreenState> {
  CalendarController({
    required CalendarRepository repository,
    required CalendarPreferencesStore preferencesStore,
  }) : _repository = repository,
       _preferencesStore = preferencesStore,
       super(
         CalendarScreenState(
           viewport: CalendarViewportState(
             viewMode: CalendarViewMode.week,
             anchorDate: DateTime.now(),
           ),
           ready: false,
         ),
       ) {
    _hydrate();
  }

  final CalendarRepository _repository;
  final CalendarPreferencesStore _preferencesStore;
  Timer? _offsetPersistDebounce;

  Future<void> _hydrate() async {
    final saved = await _preferencesStore.load();
    state = state.copyWith(viewport: saved, ready: true);
    await _repository.seedDemoData();
  }

  Future<void> _persist() => _preferencesStore.save(state.viewport);

  void _scheduleOffsetPersist() {
    _offsetPersistDebounce?.cancel();
    _offsetPersistDebounce = Timer(const Duration(milliseconds: 180), _persist);
  }

  void setViewMode(CalendarViewMode mode) {
    state = state.copyWith(viewport: state.viewport.copyWith(viewMode: mode));
    _persist();
  }

  void goToToday() {
    state = state.copyWith(
      viewport: state.viewport.copyWith(anchorDate: DateTime.now()),
    );
    _persist();
  }

  void goForward() {
    final geometry = TimelineGeometry.fromAnchor(
      state.viewport.viewMode,
      state.viewport.anchorDate,
    );
    state = state.copyWith(
      viewport: state.viewport.copyWith(
        anchorDate: geometry.moveAnchorForward(state.viewport.anchorDate),
      ),
    );
    _persist();
  }

  void goBackward() {
    final geometry = TimelineGeometry.fromAnchor(
      state.viewport.viewMode,
      state.viewport.anchorDate,
    );
    state = state.copyWith(
      viewport: state.viewport.copyWith(
        anchorDate: geometry.moveAnchorBackward(state.viewport.anchorDate),
      ),
    );
    _persist();
  }

  void shiftAnchorByPages(int delta) {
    if (delta == 0) {
      return;
    }
    final geometry = TimelineGeometry.fromAnchor(
      state.viewport.viewMode,
      state.viewport.anchorDate,
    );
    var anchorDate = state.viewport.anchorDate;
    for (var index = 0; index < delta.abs(); index++) {
      anchorDate = delta.isNegative
          ? geometry.moveAnchorBackward(anchorDate)
          : geometry.moveAnchorForward(anchorDate);
    }
    state = state.copyWith(
      viewport: state.viewport.copyWith(anchorDate: anchorDate),
    );
    _persist();
  }

  void updateScrollOffsets({double? horizontalOffset, double? verticalOffset}) {
    state = state.copyWith(
      viewport: state.viewport.copyWith(
        horizontalOffset: horizontalOffset,
        verticalOffset: verticalOffset,
      ),
    );
    _scheduleOffsetPersist();
  }

  Future<void> syncVisibleRange() async {
    final geometry = TimelineGeometry.fromAnchor(
      state.viewport.viewMode,
      state.viewport.anchorDate,
    );
    state = state.copyWith(syncInProgress: true);
    try {
      await _repository.syncRange(geometry.start, geometry.end);
    } finally {
      state = state.copyWith(syncInProgress: false);
    }
  }

  @override
  void dispose() {
    _offsetPersistDebounce?.cancel();
    super.dispose();
  }
}
