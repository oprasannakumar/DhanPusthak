import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/transaction_model.dart';

part 'app_database.g.dart';

@DataClassName('TransactionRow')
class TransactionsTable extends Table {
  TextColumn get id => text()();
  DateTimeColumn get date => dateTime()();
  TextColumn get referenceId => text()();
  TextColumn get narration => text()();
  TextColumn get flow => text()();
  TextColumn get purpose => text()();
  TextColumn get spentFor => text()();
  RealColumn get totalAmount => real()();
  BoolColumn get excludeFromMonthly => boolean().withDefault(const Constant(false))();
  TextColumn get payloadJson => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [TransactionsTable])
class AppDatabase extends _$AppDatabase {
  AppDatabase._(super.e);

  factory AppDatabase.inMemory() => AppDatabase._(NativeDatabase.memory());

  static AppDatabase? _instance;

  static AppDatabase get instance {
    _instance ??= AppDatabase._(_openConnection());
    return _instance!;
  }

  @override
  int get schemaVersion => 1;

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, 'dhanpusthak.sqlite'));
        return NativeDatabase.createInBackground(file);
      } catch (_) {
        // Fallback for unit/widget tests where path_provider is not registered.
        return NativeDatabase.memory();
      }
    });
  }

  Future<List<FinanceTransaction>> getAllTransactions() async {
    final rows = await (select(transactionsTable)
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .get();
    return rows
        .map((r) => FinanceTransaction.fromJson(
              Map<String, dynamic>.from(jsonDecode(r.payloadJson) as Map),
            ))
        .toList();
  }

  Future<void> replaceAllTransactions(List<FinanceTransaction> txs) async {
    await transaction(() async {
      await delete(transactionsTable).go();
      if (txs.isEmpty) return;
      await batch((b) {
        b.insertAllOnConflictUpdate(
          transactionsTable,
          txs.map(_toCompanion).toList(),
        );
      });
    });
  }

  Future<void> upsertTransaction(FinanceTransaction tx) async {
    final companion = _toCompanion(tx);
    await into(transactionsTable).insertOnConflictUpdate(companion);
  }

  Future<void> deleteTransactionById(String id) async {
    await (delete(transactionsTable)..where((t) => t.id.equals(id))).go();
  }

  TransactionsTableCompanion _toCompanion(FinanceTransaction tx) {
    final rowId = (tx.id != null && tx.id!.isNotEmpty) ? tx.id! : tx.referenceId;
    return TransactionsTableCompanion.insert(
      id: rowId,
      date: tx.date,
      referenceId: tx.referenceId,
      narration: tx.narration,
      flow: tx.flow,
      purpose: tx.purpose,
      spentFor: tx.spentFor,
      totalAmount: tx.totalAmount,
      excludeFromMonthly: Value(tx.excludeFromMonthly),
      payloadJson: jsonEncode(tx.toJson()),
    );
  }
}
