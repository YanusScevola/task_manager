import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:task_manager_app/core/theme/app_theme.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';
import 'package:task_manager_app/features/calendar/domain/entities/calendar_sync_source.dart';

class SyncSourcesSheet extends StatelessWidget {
  const SyncSourcesSheet({
    super.key,
    required this.sources,
    required this.syncInProgress,
    required this.onSync,
    required this.onToggle,
  });

  final List<CalendarSyncSource> sources;
  final bool syncInProgress;
  final VoidCallback onSync;
  final Future<void> Function(CalendarSourceType source, bool enabled) onToggle;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, HH:mm');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Calendar sources',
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
            const Text(
              'Local storage stays primary. External providers can be enabled or disabled independently.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            ...sources.map(
              (source) => Container(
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
                        spacing: 6,
                        children: [
                          Text(
                            source.sourceType.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            source.availability.label,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          if (source.lastSyncedAt != null)
                            Text(
                              'Last sync: ${dateFormat.format(source.lastSyncedAt!)}',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: source.enabled,
                      onChanged: source.sourceType == CalendarSourceType.local
                          ? null
                          : (value) => onToggle(source.sourceType, value),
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
