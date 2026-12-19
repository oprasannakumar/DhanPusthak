// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $TransactionsTableTable extends TransactionsTable
    with TableInfo<$TransactionsTableTable, TransactionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _referenceIdMeta = const VerificationMeta(
    'referenceId',
  );
  @override
  late final GeneratedColumn<String> referenceId = GeneratedColumn<String>(
    'reference_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _narrationMeta = const VerificationMeta(
    'narration',
  );
  @override
  late final GeneratedColumn<String> narration = GeneratedColumn<String>(
    'narration',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _flowMeta = const VerificationMeta('flow');
  @override
  late final GeneratedColumn<String> flow = GeneratedColumn<String>(
    'flow',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _purposeMeta = const VerificationMeta(
    'purpose',
  );
  @override
  late final GeneratedColumn<String> purpose = GeneratedColumn<String>(
    'purpose',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spentForMeta = const VerificationMeta(
    'spentFor',
  );
  @override
  late final GeneratedColumn<String> spentFor = GeneratedColumn<String>(
    'spent_for',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalAmountMeta = const VerificationMeta(
    'totalAmount',
  );
  @override
  late final GeneratedColumn<double> totalAmount = GeneratedColumn<double>(
    'total_amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _excludeFromMonthlyMeta =
      const VerificationMeta('excludeFromMonthly');
  @override
  late final GeneratedColumn<bool> excludeFromMonthly = GeneratedColumn<bool>(
    'exclude_from_monthly',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("exclude_from_monthly" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    date,
    referenceId,
    narration,
    flow,
    purpose,
    spentFor,
    totalAmount,
    excludeFromMonthly,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransactionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('reference_id')) {
      context.handle(
        _referenceIdMeta,
        referenceId.isAcceptableOrUnknown(
          data['reference_id']!,
          _referenceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_referenceIdMeta);
    }
    if (data.containsKey('narration')) {
      context.handle(
        _narrationMeta,
        narration.isAcceptableOrUnknown(data['narration']!, _narrationMeta),
      );
    } else if (isInserting) {
      context.missing(_narrationMeta);
    }
    if (data.containsKey('flow')) {
      context.handle(
        _flowMeta,
        flow.isAcceptableOrUnknown(data['flow']!, _flowMeta),
      );
    } else if (isInserting) {
      context.missing(_flowMeta);
    }
    if (data.containsKey('purpose')) {
      context.handle(
        _purposeMeta,
        purpose.isAcceptableOrUnknown(data['purpose']!, _purposeMeta),
      );
    } else if (isInserting) {
      context.missing(_purposeMeta);
    }
    if (data.containsKey('spent_for')) {
      context.handle(
        _spentForMeta,
        spentFor.isAcceptableOrUnknown(data['spent_for']!, _spentForMeta),
      );
    } else if (isInserting) {
      context.missing(_spentForMeta);
    }
    if (data.containsKey('total_amount')) {
      context.handle(
        _totalAmountMeta,
        totalAmount.isAcceptableOrUnknown(
          data['total_amount']!,
          _totalAmountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_totalAmountMeta);
    }
    if (data.containsKey('exclude_from_monthly')) {
      context.handle(
        _excludeFromMonthlyMeta,
        excludeFromMonthly.isAcceptableOrUnknown(
          data['exclude_from_monthly']!,
          _excludeFromMonthlyMeta,
        ),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TransactionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionRow(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      date:
          attachedDatabase.typeMapping.read(
            DriftSqlType.dateTime,
            data['${effectivePrefix}date'],
          )!,
      referenceId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}reference_id'],
          )!,
      narration:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}narration'],
          )!,
      flow:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}flow'],
          )!,
      purpose:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}purpose'],
          )!,
      spentFor:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}spent_for'],
          )!,
      totalAmount:
          attachedDatabase.typeMapping.read(
            DriftSqlType.double,
            data['${effectivePrefix}total_amount'],
          )!,
      excludeFromMonthly:
          attachedDatabase.typeMapping.read(
            DriftSqlType.bool,
            data['${effectivePrefix}exclude_from_monthly'],
          )!,
      payloadJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}payload_json'],
          )!,
    );
  }

  @override
  $TransactionsTableTable createAlias(String alias) {
    return $TransactionsTableTable(attachedDatabase, alias);
  }
}

class TransactionRow extends DataClass implements Insertable<TransactionRow> {
  final String id;
  final DateTime date;
  final String referenceId;
  final String narration;
  final String flow;
  final String purpose;
  final String spentFor;
  final double totalAmount;
  final bool excludeFromMonthly;
  final String payloadJson;
  const TransactionRow({
    required this.id,
    required this.date,
    required this.referenceId,
    required this.narration,
    required this.flow,
    required this.purpose,
    required this.spentFor,
    required this.totalAmount,
    required this.excludeFromMonthly,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date'] = Variable<DateTime>(date);
    map['reference_id'] = Variable<String>(referenceId);
    map['narration'] = Variable<String>(narration);
    map['flow'] = Variable<String>(flow);
    map['purpose'] = Variable<String>(purpose);
    map['spent_for'] = Variable<String>(spentFor);
    map['total_amount'] = Variable<double>(totalAmount);
    map['exclude_from_monthly'] = Variable<bool>(excludeFromMonthly);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  TransactionsTableCompanion toCompanion(bool nullToAbsent) {
    return TransactionsTableCompanion(
      id: Value(id),
      date: Value(date),
      referenceId: Value(referenceId),
      narration: Value(narration),
      flow: Value(flow),
      purpose: Value(purpose),
      spentFor: Value(spentFor),
      totalAmount: Value(totalAmount),
      excludeFromMonthly: Value(excludeFromMonthly),
      payloadJson: Value(payloadJson),
    );
  }

  factory TransactionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionRow(
      id: serializer.fromJson<String>(json['id']),
      date: serializer.fromJson<DateTime>(json['date']),
      referenceId: serializer.fromJson<String>(json['referenceId']),
      narration: serializer.fromJson<String>(json['narration']),
      flow: serializer.fromJson<String>(json['flow']),
      purpose: serializer.fromJson<String>(json['purpose']),
      spentFor: serializer.fromJson<String>(json['spentFor']),
      totalAmount: serializer.fromJson<double>(json['totalAmount']),
      excludeFromMonthly: serializer.fromJson<bool>(json['excludeFromMonthly']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'date': serializer.toJson<DateTime>(date),
      'referenceId': serializer.toJson<String>(referenceId),
      'narration': serializer.toJson<String>(narration),
      'flow': serializer.toJson<String>(flow),
      'purpose': serializer.toJson<String>(purpose),
      'spentFor': serializer.toJson<String>(spentFor),
      'totalAmount': serializer.toJson<double>(totalAmount),
      'excludeFromMonthly': serializer.toJson<bool>(excludeFromMonthly),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  TransactionRow copyWith({
    String? id,
    DateTime? date,
    String? referenceId,
    String? narration,
    String? flow,
    String? purpose,
    String? spentFor,
    double? totalAmount,
    bool? excludeFromMonthly,
    String? payloadJson,
  }) => TransactionRow(
    id: id ?? this.id,
    date: date ?? this.date,
    referenceId: referenceId ?? this.referenceId,
    narration: narration ?? this.narration,
    flow: flow ?? this.flow,
    purpose: purpose ?? this.purpose,
    spentFor: spentFor ?? this.spentFor,
    totalAmount: totalAmount ?? this.totalAmount,
    excludeFromMonthly: excludeFromMonthly ?? this.excludeFromMonthly,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  TransactionRow copyWithCompanion(TransactionsTableCompanion data) {
    return TransactionRow(
      id: data.id.present ? data.id.value : this.id,
      date: data.date.present ? data.date.value : this.date,
      referenceId:
          data.referenceId.present ? data.referenceId.value : this.referenceId,
      narration: data.narration.present ? data.narration.value : this.narration,
      flow: data.flow.present ? data.flow.value : this.flow,
      purpose: data.purpose.present ? data.purpose.value : this.purpose,
      spentFor: data.spentFor.present ? data.spentFor.value : this.spentFor,
      totalAmount:
          data.totalAmount.present ? data.totalAmount.value : this.totalAmount,
      excludeFromMonthly:
          data.excludeFromMonthly.present
              ? data.excludeFromMonthly.value
              : this.excludeFromMonthly,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TransactionRow(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('referenceId: $referenceId, ')
          ..write('narration: $narration, ')
          ..write('flow: $flow, ')
          ..write('purpose: $purpose, ')
          ..write('spentFor: $spentFor, ')
          ..write('totalAmount: $totalAmount, ')
          ..write('excludeFromMonthly: $excludeFromMonthly, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    date,
    referenceId,
    narration,
    flow,
    purpose,
    spentFor,
    totalAmount,
    excludeFromMonthly,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionRow &&
          other.id == this.id &&
          other.date == this.date &&
          other.referenceId == this.referenceId &&
          other.narration == this.narration &&
          other.flow == this.flow &&
          other.purpose == this.purpose &&
          other.spentFor == this.spentFor &&
          other.totalAmount == this.totalAmount &&
          other.excludeFromMonthly == this.excludeFromMonthly &&
          other.payloadJson == this.payloadJson);
}

class TransactionsTableCompanion extends UpdateCompanion<TransactionRow> {
  final Value<String> id;
  final Value<DateTime> date;
  final Value<String> referenceId;
  final Value<String> narration;
  final Value<String> flow;
  final Value<String> purpose;
  final Value<String> spentFor;
  final Value<double> totalAmount;
  final Value<bool> excludeFromMonthly;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const TransactionsTableCompanion({
    this.id = const Value.absent(),
    this.date = const Value.absent(),
    this.referenceId = const Value.absent(),
    this.narration = const Value.absent(),
    this.flow = const Value.absent(),
    this.purpose = const Value.absent(),
    this.spentFor = const Value.absent(),
    this.totalAmount = const Value.absent(),
    this.excludeFromMonthly = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsTableCompanion.insert({
    required String id,
    required DateTime date,
    required String referenceId,
    required String narration,
    required String flow,
    required String purpose,
    required String spentFor,
    required double totalAmount,
    this.excludeFromMonthly = const Value.absent(),
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       date = Value(date),
       referenceId = Value(referenceId),
       narration = Value(narration),
       flow = Value(flow),
       purpose = Value(purpose),
       spentFor = Value(spentFor),
       totalAmount = Value(totalAmount),
       payloadJson = Value(payloadJson);
  static Insertable<TransactionRow> custom({
    Expression<String>? id,
    Expression<DateTime>? date,
    Expression<String>? referenceId,
    Expression<String>? narration,
    Expression<String>? flow,
    Expression<String>? purpose,
    Expression<String>? spentFor,
    Expression<double>? totalAmount,
    Expression<bool>? excludeFromMonthly,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (date != null) 'date': date,
      if (referenceId != null) 'reference_id': referenceId,
      if (narration != null) 'narration': narration,
      if (flow != null) 'flow': flow,
      if (purpose != null) 'purpose': purpose,
      if (spentFor != null) 'spent_for': spentFor,
      if (totalAmount != null) 'total_amount': totalAmount,
      if (excludeFromMonthly != null)
        'exclude_from_monthly': excludeFromMonthly,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsTableCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? date,
    Value<String>? referenceId,
    Value<String>? narration,
    Value<String>? flow,
    Value<String>? purpose,
    Value<String>? spentFor,
    Value<double>? totalAmount,
    Value<bool>? excludeFromMonthly,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return TransactionsTableCompanion(
      id: id ?? this.id,
      date: date ?? this.date,
      referenceId: referenceId ?? this.referenceId,
      narration: narration ?? this.narration,
      flow: flow ?? this.flow,
      purpose: purpose ?? this.purpose,
      spentFor: spentFor ?? this.spentFor,
      totalAmount: totalAmount ?? this.totalAmount,
      excludeFromMonthly: excludeFromMonthly ?? this.excludeFromMonthly,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (referenceId.present) {
      map['reference_id'] = Variable<String>(referenceId.value);
    }
    if (narration.present) {
      map['narration'] = Variable<String>(narration.value);
    }
    if (flow.present) {
      map['flow'] = Variable<String>(flow.value);
    }
    if (purpose.present) {
      map['purpose'] = Variable<String>(purpose.value);
    }
    if (spentFor.present) {
      map['spent_for'] = Variable<String>(spentFor.value);
    }
    if (totalAmount.present) {
      map['total_amount'] = Variable<double>(totalAmount.value);
    }
    if (excludeFromMonthly.present) {
      map['exclude_from_monthly'] = Variable<bool>(excludeFromMonthly.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsTableCompanion(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('referenceId: $referenceId, ')
          ..write('narration: $narration, ')
          ..write('flow: $flow, ')
          ..write('purpose: $purpose, ')
          ..write('spentFor: $spentFor, ')
          ..write('totalAmount: $totalAmount, ')
          ..write('excludeFromMonthly: $excludeFromMonthly, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $TransactionsTableTable transactionsTable =
      $TransactionsTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [transactionsTable];
}

typedef $$TransactionsTableTableCreateCompanionBuilder =
    TransactionsTableCompanion Function({
      required String id,
      required DateTime date,
      required String referenceId,
      required String narration,
      required String flow,
      required String purpose,
      required String spentFor,
      required double totalAmount,
      Value<bool> excludeFromMonthly,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$TransactionsTableTableUpdateCompanionBuilder =
    TransactionsTableCompanion Function({
      Value<String> id,
      Value<DateTime> date,
      Value<String> referenceId,
      Value<String> narration,
      Value<String> flow,
      Value<String> purpose,
      Value<String> spentFor,
      Value<double> totalAmount,
      Value<bool> excludeFromMonthly,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$TransactionsTableTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionsTableTable> {
  $$TransactionsTableTableFilterComposer({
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

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get referenceId => $composableBuilder(
    column: $table.referenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get narration => $composableBuilder(
    column: $table.narration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get flow => $composableBuilder(
    column: $table.flow,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get purpose => $composableBuilder(
    column: $table.purpose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get spentFor => $composableBuilder(
    column: $table.spentFor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalAmount => $composableBuilder(
    column: $table.totalAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get excludeFromMonthly => $composableBuilder(
    column: $table.excludeFromMonthly,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransactionsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionsTableTable> {
  $$TransactionsTableTableOrderingComposer({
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

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get referenceId => $composableBuilder(
    column: $table.referenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get narration => $composableBuilder(
    column: $table.narration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get flow => $composableBuilder(
    column: $table.flow,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get purpose => $composableBuilder(
    column: $table.purpose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get spentFor => $composableBuilder(
    column: $table.spentFor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalAmount => $composableBuilder(
    column: $table.totalAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get excludeFromMonthly => $composableBuilder(
    column: $table.excludeFromMonthly,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransactionsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionsTableTable> {
  $$TransactionsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get referenceId => $composableBuilder(
    column: $table.referenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get narration =>
      $composableBuilder(column: $table.narration, builder: (column) => column);

  GeneratedColumn<String> get flow =>
      $composableBuilder(column: $table.flow, builder: (column) => column);

  GeneratedColumn<String> get purpose =>
      $composableBuilder(column: $table.purpose, builder: (column) => column);

  GeneratedColumn<String> get spentFor =>
      $composableBuilder(column: $table.spentFor, builder: (column) => column);

  GeneratedColumn<double> get totalAmount => $composableBuilder(
    column: $table.totalAmount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get excludeFromMonthly => $composableBuilder(
    column: $table.excludeFromMonthly,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$TransactionsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransactionsTableTable,
          TransactionRow,
          $$TransactionsTableTableFilterComposer,
          $$TransactionsTableTableOrderingComposer,
          $$TransactionsTableTableAnnotationComposer,
          $$TransactionsTableTableCreateCompanionBuilder,
          $$TransactionsTableTableUpdateCompanionBuilder,
          (
            TransactionRow,
            BaseReferences<
              _$AppDatabase,
              $TransactionsTableTable,
              TransactionRow
            >,
          ),
          TransactionRow,
          PrefetchHooks Function()
        > {
  $$TransactionsTableTableTableManager(
    _$AppDatabase db,
    $TransactionsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$TransactionsTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer:
              () => $$TransactionsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$TransactionsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<String> referenceId = const Value.absent(),
                Value<String> narration = const Value.absent(),
                Value<String> flow = const Value.absent(),
                Value<String> purpose = const Value.absent(),
                Value<String> spentFor = const Value.absent(),
                Value<double> totalAmount = const Value.absent(),
                Value<bool> excludeFromMonthly = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsTableCompanion(
                id: id,
                date: date,
                referenceId: referenceId,
                narration: narration,
                flow: flow,
                purpose: purpose,
                spentFor: spentFor,
                totalAmount: totalAmount,
                excludeFromMonthly: excludeFromMonthly,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime date,
                required String referenceId,
                required String narration,
                required String flow,
                required String purpose,
                required String spentFor,
                required double totalAmount,
                Value<bool> excludeFromMonthly = const Value.absent(),
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => TransactionsTableCompanion.insert(
                id: id,
                date: date,
                referenceId: referenceId,
                narration: narration,
                flow: flow,
                purpose: purpose,
                spentFor: spentFor,
                totalAmount: totalAmount,
                excludeFromMonthly: excludeFromMonthly,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable<$TransactionsTableTable, TransactionRow>(
                            table,
                          ),
                          BaseReferences<
                            _$AppDatabase,
                            $TransactionsTableTable,
                            TransactionRow
                          >(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TransactionsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransactionsTableTable,
      TransactionRow,
      $$TransactionsTableTableFilterComposer,
      $$TransactionsTableTableOrderingComposer,
      $$TransactionsTableTableAnnotationComposer,
      $$TransactionsTableTableCreateCompanionBuilder,
      $$TransactionsTableTableUpdateCompanionBuilder,
      (
        TransactionRow,
        BaseReferences<_$AppDatabase, $TransactionsTableTable, TransactionRow>,
      ),
      TransactionRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$TransactionsTableTableTableManager get transactionsTable =>
      $$TransactionsTableTableTableManager(_db, _db.transactionsTable);
}
