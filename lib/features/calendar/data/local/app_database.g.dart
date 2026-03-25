// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $TasksTable extends Tasks with TableInfo<$TasksTable, Task> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMillisMeta = const VerificationMeta(
    'startMillis',
  );
  @override
  late final GeneratedColumn<int> startMillis = GeneratedColumn<int>(
    'start_millis',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMillisMeta = const VerificationMeta(
    'endMillis',
  );
  @override
  late final GeneratedColumn<int> endMillis = GeneratedColumn<int>(
    'end_millis',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isAllDayMeta = const VerificationMeta(
    'isAllDay',
  );
  @override
  late final GeneratedColumn<bool> isAllDay = GeneratedColumn<bool>(
    'is_all_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_all_day" IN (0, 1))',
    ),
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<String> priority = GeneratedColumn<String>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recurrenceJsonMeta = const VerificationMeta(
    'recurrenceJson',
  );
  @override
  late final GeneratedColumn<String> recurrenceJson = GeneratedColumn<String>(
    'recurrence_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceTypeMeta = const VerificationMeta(
    'sourceType',
  );
  @override
  late final GeneratedColumn<String> sourceType = GeneratedColumn<String>(
    'source_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _externalEventIdMeta = const VerificationMeta(
    'externalEventId',
  );
  @override
  late final GeneratedColumn<String> externalEventId = GeneratedColumn<String>(
    'external_event_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorValueMeta = const VerificationMeta(
    'colorValue',
  );
  @override
  late final GeneratedColumn<int> colorValue = GeneratedColumn<int>(
    'color_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMillisMeta = const VerificationMeta(
    'createdAtMillis',
  );
  @override
  late final GeneratedColumn<int> createdAtMillis = GeneratedColumn<int>(
    'created_at_millis',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMillisMeta = const VerificationMeta(
    'updatedAtMillis',
  );
  @override
  late final GeneratedColumn<int> updatedAtMillis = GeneratedColumn<int>(
    'updated_at_millis',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _laneIndexMeta = const VerificationMeta(
    'laneIndex',
  );
  @override
  late final GeneratedColumn<int> laneIndex = GeneratedColumn<int>(
    'lane_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    description,
    startMillis,
    endMillis,
    isAllDay,
    priority,
    recurrenceJson,
    sourceType,
    externalEventId,
    colorValue,
    createdAtMillis,
    updatedAtMillis,
    laneIndex,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Task> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_descriptionMeta);
    }
    if (data.containsKey('start_millis')) {
      context.handle(
        _startMillisMeta,
        startMillis.isAcceptableOrUnknown(
          data['start_millis']!,
          _startMillisMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startMillisMeta);
    }
    if (data.containsKey('end_millis')) {
      context.handle(
        _endMillisMeta,
        endMillis.isAcceptableOrUnknown(data['end_millis']!, _endMillisMeta),
      );
    } else if (isInserting) {
      context.missing(_endMillisMeta);
    }
    if (data.containsKey('is_all_day')) {
      context.handle(
        _isAllDayMeta,
        isAllDay.isAcceptableOrUnknown(data['is_all_day']!, _isAllDayMeta),
      );
    } else if (isInserting) {
      context.missing(_isAllDayMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    } else if (isInserting) {
      context.missing(_priorityMeta);
    }
    if (data.containsKey('recurrence_json')) {
      context.handle(
        _recurrenceJsonMeta,
        recurrenceJson.isAcceptableOrUnknown(
          data['recurrence_json']!,
          _recurrenceJsonMeta,
        ),
      );
    }
    if (data.containsKey('source_type')) {
      context.handle(
        _sourceTypeMeta,
        sourceType.isAcceptableOrUnknown(data['source_type']!, _sourceTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceTypeMeta);
    }
    if (data.containsKey('external_event_id')) {
      context.handle(
        _externalEventIdMeta,
        externalEventId.isAcceptableOrUnknown(
          data['external_event_id']!,
          _externalEventIdMeta,
        ),
      );
    }
    if (data.containsKey('color_value')) {
      context.handle(
        _colorValueMeta,
        colorValue.isAcceptableOrUnknown(data['color_value']!, _colorValueMeta),
      );
    }
    if (data.containsKey('created_at_millis')) {
      context.handle(
        _createdAtMillisMeta,
        createdAtMillis.isAcceptableOrUnknown(
          data['created_at_millis']!,
          _createdAtMillisMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMillisMeta);
    }
    if (data.containsKey('updated_at_millis')) {
      context.handle(
        _updatedAtMillisMeta,
        updatedAtMillis.isAcceptableOrUnknown(
          data['updated_at_millis']!,
          _updatedAtMillisMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMillisMeta);
    }
    if (data.containsKey('lane_index')) {
      context.handle(
        _laneIndexMeta,
        laneIndex.isAcceptableOrUnknown(data['lane_index']!, _laneIndexMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Task map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Task(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      startMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_millis'],
      )!,
      endMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_millis'],
      )!,
      isAllDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_all_day'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}priority'],
      )!,
      recurrenceJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurrence_json'],
      ),
      sourceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_type'],
      )!,
      externalEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_event_id'],
      ),
      colorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_value'],
      ),
      createdAtMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_millis'],
      )!,
      updatedAtMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_millis'],
      )!,
      laneIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lane_index'],
      ),
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class Task extends DataClass implements Insertable<Task> {
  final String id;
  final String title;
  final String description;
  final int startMillis;
  final int endMillis;
  final bool isAllDay;
  final String priority;
  final String? recurrenceJson;
  final String sourceType;
  final String? externalEventId;
  final int? colorValue;
  final int createdAtMillis;
  final int updatedAtMillis;
  final int? laneIndex;
  const Task({
    required this.id,
    required this.title,
    required this.description,
    required this.startMillis,
    required this.endMillis,
    required this.isAllDay,
    required this.priority,
    this.recurrenceJson,
    required this.sourceType,
    this.externalEventId,
    this.colorValue,
    required this.createdAtMillis,
    required this.updatedAtMillis,
    this.laneIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['start_millis'] = Variable<int>(startMillis);
    map['end_millis'] = Variable<int>(endMillis);
    map['is_all_day'] = Variable<bool>(isAllDay);
    map['priority'] = Variable<String>(priority);
    if (!nullToAbsent || recurrenceJson != null) {
      map['recurrence_json'] = Variable<String>(recurrenceJson);
    }
    map['source_type'] = Variable<String>(sourceType);
    if (!nullToAbsent || externalEventId != null) {
      map['external_event_id'] = Variable<String>(externalEventId);
    }
    if (!nullToAbsent || colorValue != null) {
      map['color_value'] = Variable<int>(colorValue);
    }
    map['created_at_millis'] = Variable<int>(createdAtMillis);
    map['updated_at_millis'] = Variable<int>(updatedAtMillis);
    if (!nullToAbsent || laneIndex != null) {
      map['lane_index'] = Variable<int>(laneIndex);
    }
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      title: Value(title),
      description: Value(description),
      startMillis: Value(startMillis),
      endMillis: Value(endMillis),
      isAllDay: Value(isAllDay),
      priority: Value(priority),
      recurrenceJson: recurrenceJson == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceJson),
      sourceType: Value(sourceType),
      externalEventId: externalEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalEventId),
      colorValue: colorValue == null && nullToAbsent
          ? const Value.absent()
          : Value(colorValue),
      createdAtMillis: Value(createdAtMillis),
      updatedAtMillis: Value(updatedAtMillis),
      laneIndex: laneIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(laneIndex),
    );
  }

  factory Task.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Task(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      startMillis: serializer.fromJson<int>(json['startMillis']),
      endMillis: serializer.fromJson<int>(json['endMillis']),
      isAllDay: serializer.fromJson<bool>(json['isAllDay']),
      priority: serializer.fromJson<String>(json['priority']),
      recurrenceJson: serializer.fromJson<String?>(json['recurrenceJson']),
      sourceType: serializer.fromJson<String>(json['sourceType']),
      externalEventId: serializer.fromJson<String?>(json['externalEventId']),
      colorValue: serializer.fromJson<int?>(json['colorValue']),
      createdAtMillis: serializer.fromJson<int>(json['createdAtMillis']),
      updatedAtMillis: serializer.fromJson<int>(json['updatedAtMillis']),
      laneIndex: serializer.fromJson<int?>(json['laneIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'startMillis': serializer.toJson<int>(startMillis),
      'endMillis': serializer.toJson<int>(endMillis),
      'isAllDay': serializer.toJson<bool>(isAllDay),
      'priority': serializer.toJson<String>(priority),
      'recurrenceJson': serializer.toJson<String?>(recurrenceJson),
      'sourceType': serializer.toJson<String>(sourceType),
      'externalEventId': serializer.toJson<String?>(externalEventId),
      'colorValue': serializer.toJson<int?>(colorValue),
      'createdAtMillis': serializer.toJson<int>(createdAtMillis),
      'updatedAtMillis': serializer.toJson<int>(updatedAtMillis),
      'laneIndex': serializer.toJson<int?>(laneIndex),
    };
  }

  Task copyWith({
    String? id,
    String? title,
    String? description,
    int? startMillis,
    int? endMillis,
    bool? isAllDay,
    String? priority,
    Value<String?> recurrenceJson = const Value.absent(),
    String? sourceType,
    Value<String?> externalEventId = const Value.absent(),
    Value<int?> colorValue = const Value.absent(),
    int? createdAtMillis,
    int? updatedAtMillis,
    Value<int?> laneIndex = const Value.absent(),
  }) => Task(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    startMillis: startMillis ?? this.startMillis,
    endMillis: endMillis ?? this.endMillis,
    isAllDay: isAllDay ?? this.isAllDay,
    priority: priority ?? this.priority,
    recurrenceJson: recurrenceJson.present
        ? recurrenceJson.value
        : this.recurrenceJson,
    sourceType: sourceType ?? this.sourceType,
    externalEventId: externalEventId.present
        ? externalEventId.value
        : this.externalEventId,
    colorValue: colorValue.present ? colorValue.value : this.colorValue,
    createdAtMillis: createdAtMillis ?? this.createdAtMillis,
    updatedAtMillis: updatedAtMillis ?? this.updatedAtMillis,
    laneIndex: laneIndex.present ? laneIndex.value : this.laneIndex,
  );
  Task copyWithCompanion(TasksCompanion data) {
    return Task(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present
          ? data.description.value
          : this.description,
      startMillis: data.startMillis.present
          ? data.startMillis.value
          : this.startMillis,
      endMillis: data.endMillis.present ? data.endMillis.value : this.endMillis,
      isAllDay: data.isAllDay.present ? data.isAllDay.value : this.isAllDay,
      priority: data.priority.present ? data.priority.value : this.priority,
      recurrenceJson: data.recurrenceJson.present
          ? data.recurrenceJson.value
          : this.recurrenceJson,
      sourceType: data.sourceType.present
          ? data.sourceType.value
          : this.sourceType,
      externalEventId: data.externalEventId.present
          ? data.externalEventId.value
          : this.externalEventId,
      colorValue: data.colorValue.present
          ? data.colorValue.value
          : this.colorValue,
      createdAtMillis: data.createdAtMillis.present
          ? data.createdAtMillis.value
          : this.createdAtMillis,
      updatedAtMillis: data.updatedAtMillis.present
          ? data.updatedAtMillis.value
          : this.updatedAtMillis,
      laneIndex: data.laneIndex.present ? data.laneIndex.value : this.laneIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Task(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('startMillis: $startMillis, ')
          ..write('endMillis: $endMillis, ')
          ..write('isAllDay: $isAllDay, ')
          ..write('priority: $priority, ')
          ..write('recurrenceJson: $recurrenceJson, ')
          ..write('sourceType: $sourceType, ')
          ..write('externalEventId: $externalEventId, ')
          ..write('colorValue: $colorValue, ')
          ..write('createdAtMillis: $createdAtMillis, ')
          ..write('updatedAtMillis: $updatedAtMillis, ')
          ..write('laneIndex: $laneIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    description,
    startMillis,
    endMillis,
    isAllDay,
    priority,
    recurrenceJson,
    sourceType,
    externalEventId,
    colorValue,
    createdAtMillis,
    updatedAtMillis,
    laneIndex,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task &&
          other.id == this.id &&
          other.title == this.title &&
          other.description == this.description &&
          other.startMillis == this.startMillis &&
          other.endMillis == this.endMillis &&
          other.isAllDay == this.isAllDay &&
          other.priority == this.priority &&
          other.recurrenceJson == this.recurrenceJson &&
          other.sourceType == this.sourceType &&
          other.externalEventId == this.externalEventId &&
          other.colorValue == this.colorValue &&
          other.createdAtMillis == this.createdAtMillis &&
          other.updatedAtMillis == this.updatedAtMillis &&
          other.laneIndex == this.laneIndex);
}

class TasksCompanion extends UpdateCompanion<Task> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> description;
  final Value<int> startMillis;
  final Value<int> endMillis;
  final Value<bool> isAllDay;
  final Value<String> priority;
  final Value<String?> recurrenceJson;
  final Value<String> sourceType;
  final Value<String?> externalEventId;
  final Value<int?> colorValue;
  final Value<int> createdAtMillis;
  final Value<int> updatedAtMillis;
  final Value<int?> laneIndex;
  final Value<int> rowid;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.startMillis = const Value.absent(),
    this.endMillis = const Value.absent(),
    this.isAllDay = const Value.absent(),
    this.priority = const Value.absent(),
    this.recurrenceJson = const Value.absent(),
    this.sourceType = const Value.absent(),
    this.externalEventId = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.createdAtMillis = const Value.absent(),
    this.updatedAtMillis = const Value.absent(),
    this.laneIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TasksCompanion.insert({
    required String id,
    required String title,
    required String description,
    required int startMillis,
    required int endMillis,
    required bool isAllDay,
    required String priority,
    this.recurrenceJson = const Value.absent(),
    required String sourceType,
    this.externalEventId = const Value.absent(),
    this.colorValue = const Value.absent(),
    required int createdAtMillis,
    required int updatedAtMillis,
    this.laneIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       description = Value(description),
       startMillis = Value(startMillis),
       endMillis = Value(endMillis),
       isAllDay = Value(isAllDay),
       priority = Value(priority),
       sourceType = Value(sourceType),
       createdAtMillis = Value(createdAtMillis),
       updatedAtMillis = Value(updatedAtMillis);
  static Insertable<Task> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? description,
    Expression<int>? startMillis,
    Expression<int>? endMillis,
    Expression<bool>? isAllDay,
    Expression<String>? priority,
    Expression<String>? recurrenceJson,
    Expression<String>? sourceType,
    Expression<String>? externalEventId,
    Expression<int>? colorValue,
    Expression<int>? createdAtMillis,
    Expression<int>? updatedAtMillis,
    Expression<int>? laneIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (startMillis != null) 'start_millis': startMillis,
      if (endMillis != null) 'end_millis': endMillis,
      if (isAllDay != null) 'is_all_day': isAllDay,
      if (priority != null) 'priority': priority,
      if (recurrenceJson != null) 'recurrence_json': recurrenceJson,
      if (sourceType != null) 'source_type': sourceType,
      if (externalEventId != null) 'external_event_id': externalEventId,
      if (colorValue != null) 'color_value': colorValue,
      if (createdAtMillis != null) 'created_at_millis': createdAtMillis,
      if (updatedAtMillis != null) 'updated_at_millis': updatedAtMillis,
      if (laneIndex != null) 'lane_index': laneIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TasksCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? description,
    Value<int>? startMillis,
    Value<int>? endMillis,
    Value<bool>? isAllDay,
    Value<String>? priority,
    Value<String?>? recurrenceJson,
    Value<String>? sourceType,
    Value<String?>? externalEventId,
    Value<int?>? colorValue,
    Value<int>? createdAtMillis,
    Value<int>? updatedAtMillis,
    Value<int?>? laneIndex,
    Value<int>? rowid,
  }) {
    return TasksCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      startMillis: startMillis ?? this.startMillis,
      endMillis: endMillis ?? this.endMillis,
      isAllDay: isAllDay ?? this.isAllDay,
      priority: priority ?? this.priority,
      recurrenceJson: recurrenceJson ?? this.recurrenceJson,
      sourceType: sourceType ?? this.sourceType,
      externalEventId: externalEventId ?? this.externalEventId,
      colorValue: colorValue ?? this.colorValue,
      createdAtMillis: createdAtMillis ?? this.createdAtMillis,
      updatedAtMillis: updatedAtMillis ?? this.updatedAtMillis,
      laneIndex: laneIndex ?? this.laneIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (startMillis.present) {
      map['start_millis'] = Variable<int>(startMillis.value);
    }
    if (endMillis.present) {
      map['end_millis'] = Variable<int>(endMillis.value);
    }
    if (isAllDay.present) {
      map['is_all_day'] = Variable<bool>(isAllDay.value);
    }
    if (priority.present) {
      map['priority'] = Variable<String>(priority.value);
    }
    if (recurrenceJson.present) {
      map['recurrence_json'] = Variable<String>(recurrenceJson.value);
    }
    if (sourceType.present) {
      map['source_type'] = Variable<String>(sourceType.value);
    }
    if (externalEventId.present) {
      map['external_event_id'] = Variable<String>(externalEventId.value);
    }
    if (colorValue.present) {
      map['color_value'] = Variable<int>(colorValue.value);
    }
    if (createdAtMillis.present) {
      map['created_at_millis'] = Variable<int>(createdAtMillis.value);
    }
    if (updatedAtMillis.present) {
      map['updated_at_millis'] = Variable<int>(updatedAtMillis.value);
    }
    if (laneIndex.present) {
      map['lane_index'] = Variable<int>(laneIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('startMillis: $startMillis, ')
          ..write('endMillis: $endMillis, ')
          ..write('isAllDay: $isAllDay, ')
          ..write('priority: $priority, ')
          ..write('recurrenceJson: $recurrenceJson, ')
          ..write('sourceType: $sourceType, ')
          ..write('externalEventId: $externalEventId, ')
          ..write('colorValue: $colorValue, ')
          ..write('createdAtMillis: $createdAtMillis, ')
          ..write('updatedAtMillis: $updatedAtMillis, ')
          ..write('laneIndex: $laneIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncSourcesTable extends SyncSources
    with TableInfo<$SyncSourcesTable, SyncSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceTypeMeta = const VerificationMeta(
    'sourceType',
  );
  @override
  late final GeneratedColumn<String> sourceType = GeneratedColumn<String>(
    'source_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _connectedMeta = const VerificationMeta(
    'connected',
  );
  @override
  late final GeneratedColumn<bool> connected = GeneratedColumn<bool>(
    'connected',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("connected" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _availabilityMeta = const VerificationMeta(
    'availability',
  );
  @override
  late final GeneratedColumn<String> availability = GeneratedColumn<String>(
    'availability',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountLabelMeta = const VerificationMeta(
    'accountLabel',
  );
  @override
  late final GeneratedColumn<String> accountLabel = GeneratedColumn<String>(
    'account_label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSyncedAtMillisMeta =
      const VerificationMeta('lastSyncedAtMillis');
  @override
  late final GeneratedColumn<int> lastSyncedAtMillis = GeneratedColumn<int>(
    'last_synced_at_millis',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceType,
    enabled,
    connected,
    availability,
    accountLabel,
    lastSyncedAtMillis,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_type')) {
      context.handle(
        _sourceTypeMeta,
        sourceType.isAcceptableOrUnknown(data['source_type']!, _sourceTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceTypeMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('connected')) {
      context.handle(
        _connectedMeta,
        connected.isAcceptableOrUnknown(data['connected']!, _connectedMeta),
      );
    }
    if (data.containsKey('availability')) {
      context.handle(
        _availabilityMeta,
        availability.isAcceptableOrUnknown(
          data['availability']!,
          _availabilityMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_availabilityMeta);
    }
    if (data.containsKey('account_label')) {
      context.handle(
        _accountLabelMeta,
        accountLabel.isAcceptableOrUnknown(
          data['account_label']!,
          _accountLabelMeta,
        ),
      );
    }
    if (data.containsKey('last_synced_at_millis')) {
      context.handle(
        _lastSyncedAtMillisMeta,
        lastSyncedAtMillis.isAcceptableOrUnknown(
          data['last_synced_at_millis']!,
          _lastSyncedAtMillisMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceType};
  @override
  SyncSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncSource(
      sourceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_type'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      connected: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}connected'],
      )!,
      availability: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}availability'],
      )!,
      accountLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_label'],
      ),
      lastSyncedAtMillis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_synced_at_millis'],
      ),
    );
  }

  @override
  $SyncSourcesTable createAlias(String alias) {
    return $SyncSourcesTable(attachedDatabase, alias);
  }
}

class SyncSource extends DataClass implements Insertable<SyncSource> {
  final String sourceType;
  final bool enabled;
  final bool connected;
  final String availability;
  final String? accountLabel;
  final int? lastSyncedAtMillis;
  const SyncSource({
    required this.sourceType,
    required this.enabled,
    required this.connected,
    required this.availability,
    this.accountLabel,
    this.lastSyncedAtMillis,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_type'] = Variable<String>(sourceType);
    map['enabled'] = Variable<bool>(enabled);
    map['connected'] = Variable<bool>(connected);
    map['availability'] = Variable<String>(availability);
    if (!nullToAbsent || accountLabel != null) {
      map['account_label'] = Variable<String>(accountLabel);
    }
    if (!nullToAbsent || lastSyncedAtMillis != null) {
      map['last_synced_at_millis'] = Variable<int>(lastSyncedAtMillis);
    }
    return map;
  }

  SyncSourcesCompanion toCompanion(bool nullToAbsent) {
    return SyncSourcesCompanion(
      sourceType: Value(sourceType),
      enabled: Value(enabled),
      connected: Value(connected),
      availability: Value(availability),
      accountLabel: accountLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(accountLabel),
      lastSyncedAtMillis: lastSyncedAtMillis == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAtMillis),
    );
  }

  factory SyncSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncSource(
      sourceType: serializer.fromJson<String>(json['sourceType']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      connected: serializer.fromJson<bool>(json['connected']),
      availability: serializer.fromJson<String>(json['availability']),
      accountLabel: serializer.fromJson<String?>(json['accountLabel']),
      lastSyncedAtMillis: serializer.fromJson<int?>(json['lastSyncedAtMillis']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceType': serializer.toJson<String>(sourceType),
      'enabled': serializer.toJson<bool>(enabled),
      'connected': serializer.toJson<bool>(connected),
      'availability': serializer.toJson<String>(availability),
      'accountLabel': serializer.toJson<String?>(accountLabel),
      'lastSyncedAtMillis': serializer.toJson<int?>(lastSyncedAtMillis),
    };
  }

  SyncSource copyWith({
    String? sourceType,
    bool? enabled,
    bool? connected,
    String? availability,
    Value<String?> accountLabel = const Value.absent(),
    Value<int?> lastSyncedAtMillis = const Value.absent(),
  }) => SyncSource(
    sourceType: sourceType ?? this.sourceType,
    enabled: enabled ?? this.enabled,
    connected: connected ?? this.connected,
    availability: availability ?? this.availability,
    accountLabel: accountLabel.present ? accountLabel.value : this.accountLabel,
    lastSyncedAtMillis: lastSyncedAtMillis.present
        ? lastSyncedAtMillis.value
        : this.lastSyncedAtMillis,
  );
  SyncSource copyWithCompanion(SyncSourcesCompanion data) {
    return SyncSource(
      sourceType: data.sourceType.present
          ? data.sourceType.value
          : this.sourceType,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      connected: data.connected.present ? data.connected.value : this.connected,
      availability: data.availability.present
          ? data.availability.value
          : this.availability,
      accountLabel: data.accountLabel.present
          ? data.accountLabel.value
          : this.accountLabel,
      lastSyncedAtMillis: data.lastSyncedAtMillis.present
          ? data.lastSyncedAtMillis.value
          : this.lastSyncedAtMillis,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncSource(')
          ..write('sourceType: $sourceType, ')
          ..write('enabled: $enabled, ')
          ..write('connected: $connected, ')
          ..write('availability: $availability, ')
          ..write('accountLabel: $accountLabel, ')
          ..write('lastSyncedAtMillis: $lastSyncedAtMillis')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceType,
    enabled,
    connected,
    availability,
    accountLabel,
    lastSyncedAtMillis,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncSource &&
          other.sourceType == this.sourceType &&
          other.enabled == this.enabled &&
          other.connected == this.connected &&
          other.availability == this.availability &&
          other.accountLabel == this.accountLabel &&
          other.lastSyncedAtMillis == this.lastSyncedAtMillis);
}

class SyncSourcesCompanion extends UpdateCompanion<SyncSource> {
  final Value<String> sourceType;
  final Value<bool> enabled;
  final Value<bool> connected;
  final Value<String> availability;
  final Value<String?> accountLabel;
  final Value<int?> lastSyncedAtMillis;
  final Value<int> rowid;
  const SyncSourcesCompanion({
    this.sourceType = const Value.absent(),
    this.enabled = const Value.absent(),
    this.connected = const Value.absent(),
    this.availability = const Value.absent(),
    this.accountLabel = const Value.absent(),
    this.lastSyncedAtMillis = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncSourcesCompanion.insert({
    required String sourceType,
    this.enabled = const Value.absent(),
    this.connected = const Value.absent(),
    required String availability,
    this.accountLabel = const Value.absent(),
    this.lastSyncedAtMillis = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceType = Value(sourceType),
       availability = Value(availability);
  static Insertable<SyncSource> custom({
    Expression<String>? sourceType,
    Expression<bool>? enabled,
    Expression<bool>? connected,
    Expression<String>? availability,
    Expression<String>? accountLabel,
    Expression<int>? lastSyncedAtMillis,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceType != null) 'source_type': sourceType,
      if (enabled != null) 'enabled': enabled,
      if (connected != null) 'connected': connected,
      if (availability != null) 'availability': availability,
      if (accountLabel != null) 'account_label': accountLabel,
      if (lastSyncedAtMillis != null)
        'last_synced_at_millis': lastSyncedAtMillis,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncSourcesCompanion copyWith({
    Value<String>? sourceType,
    Value<bool>? enabled,
    Value<bool>? connected,
    Value<String>? availability,
    Value<String?>? accountLabel,
    Value<int?>? lastSyncedAtMillis,
    Value<int>? rowid,
  }) {
    return SyncSourcesCompanion(
      sourceType: sourceType ?? this.sourceType,
      enabled: enabled ?? this.enabled,
      connected: connected ?? this.connected,
      availability: availability ?? this.availability,
      accountLabel: accountLabel ?? this.accountLabel,
      lastSyncedAtMillis: lastSyncedAtMillis ?? this.lastSyncedAtMillis,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceType.present) {
      map['source_type'] = Variable<String>(sourceType.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (connected.present) {
      map['connected'] = Variable<bool>(connected.value);
    }
    if (availability.present) {
      map['availability'] = Variable<String>(availability.value);
    }
    if (accountLabel.present) {
      map['account_label'] = Variable<String>(accountLabel.value);
    }
    if (lastSyncedAtMillis.present) {
      map['last_synced_at_millis'] = Variable<int>(lastSyncedAtMillis.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncSourcesCompanion(')
          ..write('sourceType: $sourceType, ')
          ..write('enabled: $enabled, ')
          ..write('connected: $connected, ')
          ..write('availability: $availability, ')
          ..write('accountLabel: $accountLabel, ')
          ..write('lastSyncedAtMillis: $lastSyncedAtMillis, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $SyncSourcesTable syncSources = $SyncSourcesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [tasks, syncSources];
}

typedef $$TasksTableCreateCompanionBuilder =
    TasksCompanion Function({
      required String id,
      required String title,
      required String description,
      required int startMillis,
      required int endMillis,
      required bool isAllDay,
      required String priority,
      Value<String?> recurrenceJson,
      required String sourceType,
      Value<String?> externalEventId,
      Value<int?> colorValue,
      required int createdAtMillis,
      required int updatedAtMillis,
      Value<int?> laneIndex,
      Value<int> rowid,
    });
typedef $$TasksTableUpdateCompanionBuilder =
    TasksCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> description,
      Value<int> startMillis,
      Value<int> endMillis,
      Value<bool> isAllDay,
      Value<String> priority,
      Value<String?> recurrenceJson,
      Value<String> sourceType,
      Value<String?> externalEventId,
      Value<int?> colorValue,
      Value<int> createdAtMillis,
      Value<int> updatedAtMillis,
      Value<int?> laneIndex,
      Value<int> rowid,
    });

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMillis => $composableBuilder(
    column: $table.startMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMillis => $composableBuilder(
    column: $table.endMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isAllDay => $composableBuilder(
    column: $table.isAllDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recurrenceJson => $composableBuilder(
    column: $table.recurrenceJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalEventId => $composableBuilder(
    column: $table.externalEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMillis => $composableBuilder(
    column: $table.createdAtMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMillis => $composableBuilder(
    column: $table.updatedAtMillis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get laneIndex => $composableBuilder(
    column: $table.laneIndex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMillis => $composableBuilder(
    column: $table.startMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMillis => $composableBuilder(
    column: $table.endMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isAllDay => $composableBuilder(
    column: $table.isAllDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurrenceJson => $composableBuilder(
    column: $table.recurrenceJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalEventId => $composableBuilder(
    column: $table.externalEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMillis => $composableBuilder(
    column: $table.createdAtMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMillis => $composableBuilder(
    column: $table.updatedAtMillis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get laneIndex => $composableBuilder(
    column: $table.laneIndex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<int> get startMillis => $composableBuilder(
    column: $table.startMillis,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endMillis =>
      $composableBuilder(column: $table.endMillis, builder: (column) => column);

  GeneratedColumn<bool> get isAllDay =>
      $composableBuilder(column: $table.isAllDay, builder: (column) => column);

  GeneratedColumn<String> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<String> get recurrenceJson => $composableBuilder(
    column: $table.recurrenceJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get externalEventId => $composableBuilder(
    column: $table.externalEventId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMillis => $composableBuilder(
    column: $table.createdAtMillis,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMillis => $composableBuilder(
    column: $table.updatedAtMillis,
    builder: (column) => column,
  );

  GeneratedColumn<int> get laneIndex =>
      $composableBuilder(column: $table.laneIndex, builder: (column) => column);
}

class $$TasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasksTable,
          Task,
          $$TasksTableFilterComposer,
          $$TasksTableOrderingComposer,
          $$TasksTableAnnotationComposer,
          $$TasksTableCreateCompanionBuilder,
          $$TasksTableUpdateCompanionBuilder,
          (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
          Task,
          PrefetchHooks Function()
        > {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<int> startMillis = const Value.absent(),
                Value<int> endMillis = const Value.absent(),
                Value<bool> isAllDay = const Value.absent(),
                Value<String> priority = const Value.absent(),
                Value<String?> recurrenceJson = const Value.absent(),
                Value<String> sourceType = const Value.absent(),
                Value<String?> externalEventId = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<int> createdAtMillis = const Value.absent(),
                Value<int> updatedAtMillis = const Value.absent(),
                Value<int?> laneIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion(
                id: id,
                title: title,
                description: description,
                startMillis: startMillis,
                endMillis: endMillis,
                isAllDay: isAllDay,
                priority: priority,
                recurrenceJson: recurrenceJson,
                sourceType: sourceType,
                externalEventId: externalEventId,
                colorValue: colorValue,
                createdAtMillis: createdAtMillis,
                updatedAtMillis: updatedAtMillis,
                laneIndex: laneIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String description,
                required int startMillis,
                required int endMillis,
                required bool isAllDay,
                required String priority,
                Value<String?> recurrenceJson = const Value.absent(),
                required String sourceType,
                Value<String?> externalEventId = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                required int createdAtMillis,
                required int updatedAtMillis,
                Value<int?> laneIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion.insert(
                id: id,
                title: title,
                description: description,
                startMillis: startMillis,
                endMillis: endMillis,
                isAllDay: isAllDay,
                priority: priority,
                recurrenceJson: recurrenceJson,
                sourceType: sourceType,
                externalEventId: externalEventId,
                colorValue: colorValue,
                createdAtMillis: createdAtMillis,
                updatedAtMillis: updatedAtMillis,
                laneIndex: laneIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasksTable,
      Task,
      $$TasksTableFilterComposer,
      $$TasksTableOrderingComposer,
      $$TasksTableAnnotationComposer,
      $$TasksTableCreateCompanionBuilder,
      $$TasksTableUpdateCompanionBuilder,
      (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
      Task,
      PrefetchHooks Function()
    >;
typedef $$SyncSourcesTableCreateCompanionBuilder =
    SyncSourcesCompanion Function({
      required String sourceType,
      Value<bool> enabled,
      Value<bool> connected,
      required String availability,
      Value<String?> accountLabel,
      Value<int?> lastSyncedAtMillis,
      Value<int> rowid,
    });
typedef $$SyncSourcesTableUpdateCompanionBuilder =
    SyncSourcesCompanion Function({
      Value<String> sourceType,
      Value<bool> enabled,
      Value<bool> connected,
      Value<String> availability,
      Value<String?> accountLabel,
      Value<int?> lastSyncedAtMillis,
      Value<int> rowid,
    });

class $$SyncSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $SyncSourcesTable> {
  $$SyncSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get connected => $composableBuilder(
    column: $table.connected,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get availability => $composableBuilder(
    column: $table.availability,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountLabel => $composableBuilder(
    column: $table.accountLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSyncedAtMillis => $composableBuilder(
    column: $table.lastSyncedAtMillis,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncSourcesTable> {
  $$SyncSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get connected => $composableBuilder(
    column: $table.connected,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get availability => $composableBuilder(
    column: $table.availability,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountLabel => $composableBuilder(
    column: $table.accountLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSyncedAtMillis => $composableBuilder(
    column: $table.lastSyncedAtMillis,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncSourcesTable> {
  $$SyncSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceType => $composableBuilder(
    column: $table.sourceType,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<bool> get connected =>
      $composableBuilder(column: $table.connected, builder: (column) => column);

  GeneratedColumn<String> get availability => $composableBuilder(
    column: $table.availability,
    builder: (column) => column,
  );

  GeneratedColumn<String> get accountLabel => $composableBuilder(
    column: $table.accountLabel,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSyncedAtMillis => $composableBuilder(
    column: $table.lastSyncedAtMillis,
    builder: (column) => column,
  );
}

class $$SyncSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncSourcesTable,
          SyncSource,
          $$SyncSourcesTableFilterComposer,
          $$SyncSourcesTableOrderingComposer,
          $$SyncSourcesTableAnnotationComposer,
          $$SyncSourcesTableCreateCompanionBuilder,
          $$SyncSourcesTableUpdateCompanionBuilder,
          (
            SyncSource,
            BaseReferences<_$AppDatabase, $SyncSourcesTable, SyncSource>,
          ),
          SyncSource,
          PrefetchHooks Function()
        > {
  $$SyncSourcesTableTableManager(_$AppDatabase db, $SyncSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceType = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<bool> connected = const Value.absent(),
                Value<String> availability = const Value.absent(),
                Value<String?> accountLabel = const Value.absent(),
                Value<int?> lastSyncedAtMillis = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncSourcesCompanion(
                sourceType: sourceType,
                enabled: enabled,
                connected: connected,
                availability: availability,
                accountLabel: accountLabel,
                lastSyncedAtMillis: lastSyncedAtMillis,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceType,
                Value<bool> enabled = const Value.absent(),
                Value<bool> connected = const Value.absent(),
                required String availability,
                Value<String?> accountLabel = const Value.absent(),
                Value<int?> lastSyncedAtMillis = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncSourcesCompanion.insert(
                sourceType: sourceType,
                enabled: enabled,
                connected: connected,
                availability: availability,
                accountLabel: accountLabel,
                lastSyncedAtMillis: lastSyncedAtMillis,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncSourcesTable,
      SyncSource,
      $$SyncSourcesTableFilterComposer,
      $$SyncSourcesTableOrderingComposer,
      $$SyncSourcesTableAnnotationComposer,
      $$SyncSourcesTableCreateCompanionBuilder,
      $$SyncSourcesTableUpdateCompanionBuilder,
      (
        SyncSource,
        BaseReferences<_$AppDatabase, $SyncSourcesTable, SyncSource>,
      ),
      SyncSource,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$SyncSourcesTableTableManager get syncSources =>
      $$SyncSourcesTableTableManager(_db, _db.syncSources);
}
