import 'package:flutter/material.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_view_mode.dart';

class CalendarTopBar extends StatelessWidget {
  const CalendarTopBar({
    super.key,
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
            ViewModeScale(selectedMode: selectedMode),
            ViewModeSlider(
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
                      ViewModeScale(selectedMode: selectedMode),
                      ViewModeSlider(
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

class ViewModeSlider extends StatelessWidget {
  const ViewModeSlider({
    super.key,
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
                      const Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: ViewModeBoundaryMarker(),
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

class ViewModeScale extends StatelessWidget {
  const ViewModeScale({super.key, required this.selectedMode});

  final CalendarViewMode selectedMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ViewModeScaleLabels(selectedMode: selectedMode),
    );
  }
}

class ViewModeScaleLabels extends StatelessWidget {
  const ViewModeScaleLabels({super.key, required this.selectedMode});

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

class ViewModeBoundaryMarker extends StatelessWidget {
  const ViewModeBoundaryMarker({super.key});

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
