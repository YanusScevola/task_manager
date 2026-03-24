enum RecurrenceFrequency {
  none('Does not repeat'),
  hourly('Every hour'),
  daily('Every day'),
  weekly('Every week'),
  monthly('Every month'),
  yearly('Every year');

  const RecurrenceFrequency(this.label);

  final String label;

  static RecurrenceFrequency fromName(String value) {
    return RecurrenceFrequency.values.firstWhere(
      (item) => item.name == value,
      orElse: () => RecurrenceFrequency.none,
    );
  }
}

class RecurrenceRule {
  const RecurrenceRule({
    required this.frequency,
    this.interval = 1,
    this.until,
    this.count,
    this.byWeekday = const <int>[],
    this.byMonthDay = const <int>[],
    this.timezone,
  });

  final RecurrenceFrequency frequency;
  final int interval;
  final DateTime? until;
  final int? count;
  final List<int> byWeekday;
  final List<int> byMonthDay;
  final String? timezone;

  bool get isRepeating => frequency != RecurrenceFrequency.none;

  Map<String, Object?> toJson() {
    return {
      'frequency': frequency.name,
      'interval': interval,
      'until': until?.toIso8601String(),
      'count': count,
      'byWeekday': byWeekday,
      'byMonthDay': byMonthDay,
      'timezone': timezone,
    };
  }

  factory RecurrenceRule.fromJson(Map<String, Object?> json) {
    return RecurrenceRule(
      frequency: RecurrenceFrequency.fromName(
        json['frequency'] as String? ?? RecurrenceFrequency.none.name,
      ),
      interval: json['interval'] as int? ?? 1,
      until: json['until'] == null
          ? null
          : DateTime.tryParse(json['until'] as String),
      count: json['count'] as int?,
      byWeekday: ((json['byWeekday'] as List<dynamic>?) ?? const <dynamic>[])
          .cast<int>(),
      byMonthDay: ((json['byMonthDay'] as List<dynamic>?) ?? const <dynamic>[])
          .cast<int>(),
      timezone: json['timezone'] as String?,
    );
  }

  RecurrenceRule copyWith({
    RecurrenceFrequency? frequency,
    int? interval,
    DateTime? until,
    int? count,
    List<int>? byWeekday,
    List<int>? byMonthDay,
    String? timezone,
  }) {
    return RecurrenceRule(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      until: until ?? this.until,
      count: count ?? this.count,
      byWeekday: byWeekday ?? this.byWeekday,
      byMonthDay: byMonthDay ?? this.byMonthDay,
      timezone: timezone ?? this.timezone,
    );
  }

  static const none = RecurrenceRule(frequency: RecurrenceFrequency.none);
}
