import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager_app/features/calendar/data/preferences/calendar_preferences_store.dart';
import 'package:task_manager_app/features/calendar/data/repositories/calendar_repository_impl.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_occurrence.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_task.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_timeline_orientation.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_viewport_state.dart';
import 'package:task_manager_app/features/calendar/domain/repositories/calendar_repository.dart';
import 'package:task_manager_app/features/calendar/domain/services/recurrence_expander.dart';
import 'package:task_manager_app/features/calendar/domain/services/timeline_geometry.dart';

class CalendarScreenState {
  const CalendarScreenState({
    required this.viewport,
    required this.pages,
    required this.currentPageIndex,
    required this.ready,
    this.syncInProgress = false,
  });

  final CalendarViewportState viewport;
  final List<TimelinePage> pages;
  final int currentPageIndex;
  final bool ready;
  final bool syncInProgress;

  CalendarScreenState copyWith({
    CalendarViewportState? viewport,
    List<TimelinePage>? pages,
    int? currentPageIndex,
    bool? ready,
    bool? syncInProgress,
  }) {
    return CalendarScreenState(
      viewport: viewport ?? this.viewport,
      pages: pages ?? this.pages,
      currentPageIndex: currentPageIndex ?? this.currentPageIndex,
      ready: ready ?? this.ready,
      syncInProgress: syncInProgress ?? this.syncInProgress,
    );
  }
}

class PageCacheUpdate {
  const PageCacheUpdate({
    required this.pagesChanged,
    required this.currentPageIndex,
  });

  final bool pagesChanged;
  final int currentPageIndex;
}

class _BufferedPageCacheState {
  const _BufferedPageCacheState({
    required this.pages,
    required this.currentPageIndex,
    required this.pagesChanged,
  });

  final List<TimelinePage> pages;
  final int currentPageIndex;
  final bool pagesChanged;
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
  final pages = ref.watch(
    calendarControllerProvider.select((state) => state.pages),
  );
  final currentPageIndex = ref.watch(
    calendarControllerProvider.select((state) => state.currentPageIndex),
  );
  return TimelineGeometry.fromPages(viewMode, pages, currentPageIndex);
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
  static const _pageLoadBatchSize = 4;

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
             zoomLevel: CalendarViewMode.week.index.toDouble(),
           ),
           pages: _initialPagesForAnchor(CalendarViewMode.week, DateTime.now()),
           currentPageIndex: timelineInteractiveBufferedPageCount,
           ready: false,
         ),
       ) {
    _hydrate();
  }

  final CalendarRepository _repository;
  final CalendarPreferencesStore _preferencesStore;
  Timer? _offsetPersistDebounce;
  String? _lastZoomControllerLogSignature;

  Future<void> _hydrate() async {
    final saved = await _preferencesStore.load();
    final initialCache = _pageCacheForFocus(saved.viewMode, saved.anchorDate);
    state = state.copyWith(
      viewport: saved,
      pages: initialCache.pages,
      currentPageIndex: initialCache.currentPageIndex,
      ready: true,
    );
    _logZoomControllerState('hydrate');
    await _repository.seedDemoData();
  }

  Future<void> _persist() => _preferencesStore.save(state.viewport);

  void _scheduleOffsetPersist() {
    _offsetPersistDebounce?.cancel();
    _offsetPersistDebounce = Timer(const Duration(milliseconds: 180), _persist);
  }

  void setViewMode(CalendarViewMode mode, {DateTime? focusDate}) {
    final anchorDate = focusDate ?? state.viewport.anchorDate;
    final cache = _pageCacheForFocus(mode, anchorDate);
    state = state.copyWith(
      viewport: state.viewport.copyWith(
        viewMode: mode,
        anchorDate: anchorDate,
        zoomLevel: mode.index.toDouble(),
      ),
      pages: cache.pages,
      currentPageIndex: cache.currentPageIndex,
    );
    _logZoomControllerState('set-view-mode');
    _persist();
  }

  void setZoomLevel(double zoomLevel, {DateTime? focusDate}) {
    final clampedZoom = clampCalendarZoomLevel(zoomLevel);
    final targetMode = calendarViewModeForZoomLevel(clampedZoom);
    final anchorDate = focusDate ?? state.viewport.anchorDate;
    if (targetMode != state.viewport.viewMode) {
      final cache = _pageCacheForFocus(targetMode, anchorDate);
      state = state.copyWith(
        viewport: state.viewport.copyWith(
          viewMode: targetMode,
          anchorDate: anchorDate,
          zoomLevel: clampedZoom,
        ),
        pages: cache.pages,
        currentPageIndex: cache.currentPageIndex,
      );
    } else {
      state = state.copyWith(
        viewport: state.viewport.copyWith(
          anchorDate: anchorDate,
          zoomLevel: clampedZoom,
        ),
        currentPageIndex: _currentPageIndexForFocus(
          state.pages,
          anchorDate,
          fallbackIndex: state.currentPageIndex,
        ),
      );
    }
    _logZoomControllerState('set-zoom');
    _scheduleOffsetPersist();
  }

  void goToToday() {
    final anchorDate = DateTime.now();
    final cache = _pageCacheForFocus(state.viewport.viewMode, anchorDate);
    state = state.copyWith(
      viewport: state.viewport.copyWith(anchorDate: anchorDate),
      pages: cache.pages,
      currentPageIndex: cache.currentPageIndex,
    );
    _logZoomControllerState('go-to-today');
    _persist();
  }

  void setTimelineOrientation(
    CalendarTimelineOrientation orientation, {
    DateTime? focusDate,
  }) {
    final anchorDate = focusDate ?? state.viewport.anchorDate;
    final cache = _pageCacheForFocus(state.viewport.viewMode, anchorDate);
    state = state.copyWith(
      viewport: state.viewport.copyWith(
        timelineOrientation: orientation,
        anchorDate: anchorDate,
        horizontalOffset: 0,
        verticalOffset: 0,
      ),
      pages: cache.pages,
      currentPageIndex: cache.currentPageIndex,
    );
    _logZoomControllerState('set-orientation');
    _persist();
  }

  void goForward() {
    moveCurrentPageBy(1);
  }

  void goBackward() {
    moveCurrentPageBy(-1);
  }

  void shiftAnchorByPages(int delta) {
    moveCurrentPageBy(delta);
  }

  void moveCurrentPageBy(int delta) {
    if (delta == 0) {
      return;
    }
    var pages = List<TimelinePage>.of(state.pages);
    var currentPageIndex = state.currentPageIndex;
    final mode = state.viewport.viewMode;
    for (var index = 0; index < delta.abs(); index++) {
      if (delta.isNegative) {
        if (currentPageIndex == 0) {
          pages = [_previousPageFor(pages.first, mode), ...pages];
        } else {
          currentPageIndex -= 1;
          continue;
        }
      } else {
        if (currentPageIndex == pages.length - 1) {
          pages = [...pages, _nextPageFor(pages.last, mode)];
        }
        currentPageIndex += 1;
      }
    }
    final bufferedState = _ensureBufferedAroundIndex(
      pages: pages,
      currentPageIndex: currentPageIndex,
      mode: mode,
    );
    _setPageCacheState(
      pages: bufferedState.pages,
      currentPageIndex: bufferedState.currentPageIndex,
      focusDate: bufferedState.pages[bufferedState.currentPageIndex].anchor,
      persistImmediately: true,
    );
  }

  PageCacheUpdate ensurePageForDate(DateTime date) {
    var pages = List<TimelinePage>.of(state.pages);
    final mode = state.viewport.viewMode;
    var pagesChanged = false;

    int addedBefore = 0;
    while (date.isBefore(pages.first.start)) {
      pages = [_previousPageFor(pages.first, mode), ...pages];
      pagesChanged = true;
      addedBefore++;
    }

    int addedAfter = 0;
    while (!date.isBefore(pages.last.end)) {
      pages = [...pages, _nextPageFor(pages.last, mode)];
      pagesChanged = true;
      addedAfter++;
    }

    final targetPageIndex = _currentPageIndexForFocus(
      pages,
      state.viewport.anchorDate,
      fallbackIndex: state.currentPageIndex,
    );
    final bufferedState = _ensureBufferedAroundIndex(
      pages: pages,
      currentPageIndex: targetPageIndex,
      mode: mode,
    );
    final didChangePages = pagesChanged || bufferedState.pagesChanged;
    if (didChangePages ||
        bufferedState.currentPageIndex != state.currentPageIndex) {
      _setPageCacheState(
        pages: bufferedState.pages,
        currentPageIndex: bufferedState.currentPageIndex,
        focusDate: state.viewport.anchorDate,
        persistImmediately: false,
      );
      _logZoomControllerState(
        'prefetch',
        note:
            'edge=${_formatLogDateTime(date)} '
            'addedBefore=$addedBefore addedAfter=$addedAfter '
            'buffered=${bufferedState.pagesChanged}',
      );
      _scheduleOffsetPersist();
    }

    return PageCacheUpdate(
      pagesChanged: didChangePages,
      currentPageIndex: bufferedState.currentPageIndex,
    );
  }

  void updateScrollOffsets({
    double? horizontalOffset,
    double? verticalOffset,
    DateTime? focusDate,
  }) {
    final nextFocusDate = focusDate ?? state.viewport.anchorDate;
    state = state.copyWith(
      viewport: state.viewport.copyWith(
        anchorDate: nextFocusDate,
        horizontalOffset: horizontalOffset,
        verticalOffset: verticalOffset,
      ),
      currentPageIndex: _currentPageIndexForFocus(
        state.pages,
        nextFocusDate,
        fallbackIndex: state.currentPageIndex,
      ),
    );
    _scheduleOffsetPersist();
  }

  Future<void> syncVisibleRange() async {
    final startIndex = state.currentPageIndex > 0
        ? state.currentPageIndex - 1
        : 0;
    final endIndex = state.currentPageIndex < state.pages.length - 1
        ? state.currentPageIndex + 1
        : state.pages.length - 1;
    state = state.copyWith(syncInProgress: true);
    try {
      await _repository.syncRange(
        state.pages[startIndex].start,
        state.pages[endIndex].end,
      );
    } finally {
      state = state.copyWith(syncInProgress: false);
    }
  }

  void _setPageCacheState({
    required List<TimelinePage> pages,
    required int currentPageIndex,
    required DateTime focusDate,
    required bool persistImmediately,
  }) {
    state = state.copyWith(
      viewport: state.viewport.copyWith(anchorDate: focusDate),
      pages: pages,
      currentPageIndex: currentPageIndex,
    );
    _logZoomControllerState(persistImmediately ? 'page-shift' : 'page-cache');
    if (persistImmediately) {
      _persist();
    }
  }

  TimelinePage _previousPageFor(TimelinePage page, CalendarViewMode mode) {
    return TimelineGeometry.pageFor(
      mode,
      TimelineGeometry.moveAnchorBackwardForMode(mode, page.anchor),
    );
  }

  TimelinePage _nextPageFor(TimelinePage page, CalendarViewMode mode) {
    return TimelineGeometry.pageFor(
      mode,
      TimelineGeometry.moveAnchorForwardForMode(mode, page.anchor),
    );
  }

  static List<TimelinePage> _initialPagesForAnchor(
    CalendarViewMode mode,
    DateTime anchor,
  ) {
    return TimelineGeometry.initialPagesForAnchor(
      mode,
      anchor,
      bufferedPageCount: timelineInteractiveBufferedPageCount,
    );
  }

  _BufferedPageCacheState _pageCacheForFocus(
    CalendarViewMode mode,
    DateTime focusDate,
  ) {
    final pages = _initialPagesForAnchor(mode, focusDate);
    final currentPageIndex = _currentPageIndexForFocus(
      pages,
      focusDate,
      fallbackIndex: timelineInteractiveBufferedPageCount.clamp(
        0,
        pages.length - 1,
      ),
    );
    return _ensureBufferedAroundIndex(
      pages: pages,
      currentPageIndex: currentPageIndex,
      mode: mode,
    );
  }

  _BufferedPageCacheState _ensureBufferedAroundIndex({
    required List<TimelinePage> pages,
    required int currentPageIndex,
    required CalendarViewMode mode,
  }) {
    var nextPages = List<TimelinePage>.of(pages);
    var nextCurrentPageIndex = currentPageIndex;
    var pagesChanged = false;

    while (nextCurrentPageIndex < timelineInteractiveBufferedPageCount) {
      for (var index = 0; index < _pageLoadBatchSize; index++) {
        nextPages = [_previousPageFor(nextPages.first, mode), ...nextPages];
        nextCurrentPageIndex += 1;
      }
      pagesChanged = true;
    }

    while (nextPages.length - 1 - nextCurrentPageIndex <
        timelineInteractiveBufferedPageCount) {
      for (var index = 0; index < _pageLoadBatchSize; index++) {
        nextPages = [...nextPages, _nextPageFor(nextPages.last, mode)];
      }
      pagesChanged = true;
    }

    return _BufferedPageCacheState(
      pages: nextPages,
      currentPageIndex: nextCurrentPageIndex,
      pagesChanged: pagesChanged,
    );
  }

  int? _indexOfPageContaining(List<TimelinePage> pages, DateTime date) {
    for (var index = 0; index < pages.length; index++) {
      final page = pages[index];
      if (!date.isBefore(page.start) && date.isBefore(page.end)) {
        return index;
      }
    }
    return null;
  }

  int _currentPageIndexForFocus(
    List<TimelinePage> pages,
    DateTime focusDate, {
    required int fallbackIndex,
  }) {
    return _indexOfPageContaining(pages, focusDate) ??
        fallbackIndex.clamp(0, pages.length - 1);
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

  void _logZoomControllerState(String action, {String? note}) {
    if (!kDebugMode || state.pages.isEmpty) {
      return;
    }
    final currentPage = state.pages[state.currentPageIndex];
    final signature = [
      action,
      state.viewport.viewMode.name,
      state.viewport.timelineOrientation.name,
      state.viewport.anchorDate.toIso8601String(),
      _formatLogDouble(state.viewport.zoomLevel, 3),
      state.currentPageIndex,
      state.pages.length,
      _formatLogDouble(state.viewport.horizontalOffset, 1),
      _formatLogDouble(state.viewport.verticalOffset, 1),
      if (note != null) note,
    ].join('|');
    if (_lastZoomControllerLogSignature == signature) {
      return;
    }
    _lastZoomControllerLogSignature = signature;
    debugPrint(
      '[timeline.controller.$action] '
      'mode=${state.viewport.viewMode.name} '
      'orientation=${state.viewport.timelineOrientation.name} '
      'zoom=${_formatLogDouble(state.viewport.zoomLevel, 3)} '
      'anchor=${_formatLogDateTime(state.viewport.anchorDate)} '
      'pageIndex=${state.currentPageIndex}/${state.pages.length - 1} '
      'page=${_formatLogDateTime(currentPage.start)} -> ${_formatLogDateTime(currentPage.end)} '
      'hOffset=${_formatLogDouble(state.viewport.horizontalOffset, 1)} '
      'vOffset=${_formatLogDouble(state.viewport.verticalOffset, 1)}'
      '${note == null ? '' : ' $note'}',
    );
  }

  @override
  void dispose() {
    _offsetPersistDebounce?.cancel();
    super.dispose();
  }
}
