import 'package:task_manager_app/features/calendar/domain/entities/calendar_source_type.dart';

enum SyncAvailability {
  ready('Ready'),
  requiresConfiguration('Needs configuration'),
  platformLimited('Platform limited'),
  unavailable('Unavailable');

  const SyncAvailability(this.label);

  final String label;
}

class CalendarSyncSource {
  const CalendarSyncSource({
    required this.sourceType,
    required this.enabled,
    required this.connected,
    required this.availability,
    this.accountLabel,
    this.lastSyncedAt,
  });

  final CalendarSourceType sourceType;
  final bool enabled;
  final bool connected;
  final SyncAvailability availability;
  final String? accountLabel;
  final DateTime? lastSyncedAt;

  CalendarSyncSource copyWith({
    CalendarSourceType? sourceType,
    bool? enabled,
    bool? connected,
    SyncAvailability? availability,
    String? accountLabel,
    DateTime? lastSyncedAt,
  }) {
    return CalendarSyncSource(
      sourceType: sourceType ?? this.sourceType,
      enabled: enabled ?? this.enabled,
      connected: connected ?? this.connected,
      availability: availability ?? this.availability,
      accountLabel: accountLabel ?? this.accountLabel,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}
