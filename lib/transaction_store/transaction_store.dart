import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

part 'transaction_store.g.dart';

late final TransactionStore transactionStore;
final int transactionStoreApplicationId = _generateApplicationId(
  "com.jhubi1.apps.microcosmic_pos",
);

class Transactions extends Table {
  IntColumn get id => integer().unique()();
  IntColumn get timestamp => integer()();
  TextColumn get data => text().map(
    TypeConverter.json2(fromJson: (json) => json as Map<String, dynamic>?),
  )();
  BlobColumn get receipt => blob()();

  @override
  Set<Column<Object>>? get primaryKey => {id};
}

@DriftDatabase(tables: [Transactions])
class TransactionStore extends _$TransactionStore {
  TransactionStore([QueryExecutor? executor])
    : super(executor ?? _openConnection());
  static QueryExecutor _openConnection() => NativeDatabase.createInBackground(
    File("data/transactions.db"),
    setup: (db) {
      assert(
        _debugCheckHasCipher(db),
        "Database cannot be encrypted because the SQLite library did not include the SQLCipher extension.",
      );

      db
        // ..execute("PRAGMA key = 'passphrase'")
        ..execute("PRAGMA application_id = $transactionStoreApplicationId")
        ..execute("PRAGMA auto_vacuum = FULL")
        ..execute("PRAGMA foreign_keys = ON")
        ..execute("PRAGMA journal_mode = WAL");
    },
  );

  @override
  int get schemaVersion => 1;
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (Migrator m, int from, int to) async {
      // if (from < 2) {
      // }
    },
  );
}

bool _debugCheckHasCipher(Database database) =>
    database.select("PRAGMA cipher").isNotEmpty;
int _generateApplicationId(String appId) {
  final value = ByteData.sublistView(
    Uint8List.fromList(sha256.convert(utf8.encode(appId)).bytes),
  ).getInt32(0, Endian.big);
  return value == 0 ? 1 : value;
}

extension EnsureOpen on TransactionStore {
  Future<void> ensureOpen() async => customSelect("SELECT 1;").getSingle();
}

extension SafeExit on TransactionStore {
  Future<void> safeExit() async {
    // prevent issues with unclosed connections when the app is terminated
    await ensureOpen();

    // optimization
    await customStatement("PRAGMA optimize");
    await customStatement("PRAGMA wal_checkpoint");

    await close();
  }
}
