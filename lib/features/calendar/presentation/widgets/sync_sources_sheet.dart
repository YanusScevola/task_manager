import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_timeline_orientation.dart';

class CalendarSettingsSheet extends StatelessWidget {
  const CalendarSettingsSheet({
    super.key,
    required this.sources,
    required this.syncInProgress,
    required this.timelineOrientation,
    required this.onSync,
    required this.onOrientationChanged,
    required this.onToggleSource,
  });

  final List<CalendarSyncSource> sources;
  final bool syncInProgress;
  final CalendarTimelineOrientation timelineOrientation;
  final VoidCallback onSync;
  final ValueChanged<bool> onOrientationChanged;
  final Future<void> Function(CalendarSourceType source, bool enabled)
  onToggleSource;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, HH:mm');

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Settings',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: syncInProgress ? null : onSync,
                  icon: syncInProgress
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  label: const Text('Sync now'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Calendar',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            _SettingsSwitchTile(
              title: 'Vertical timeline',
              subtitle:
                  'Switch the timeline between horizontal and vertical orientation.',
              value:
                  timelineOrientation == CalendarTimelineOrientation.vertical,
              onChanged: onOrientationChanged,
            ),
            const SizedBox(height: 18),
            const Text(
              'Calendar sources',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Local storage stays primary. External providers can be enabled or disabled independently.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            ...sources.map(
              (source) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.panelRaised,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: source.sourceType == CalendarSourceType.local
                            ? AppTheme.accentBlue
                            : source.connected
                            ? AppTheme.accentYellow
                            : AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            source.sourceType.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            source.availability.label,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          if (source.lastSyncedAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Last sync: ${dateFormat.format(source.lastSyncedAt!)}',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: source.enabled,
                      onChanged: source.sourceType == CalendarSourceType.local
                          ? null
                          : (value) => onToggleSource(source.sourceType, value),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  const _SettingsSwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.panelRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
