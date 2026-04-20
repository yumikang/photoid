import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import 'daos/accounts_dao.dart';
import 'daos/edit_history_dao.dart';
import 'daos/purchases_dao.dart';
import 'daos/settings_dao.dart';
import 'tables/accounts.dart';
import 'tables/edit_history.dart';
import 'tables/purchases.dart';
import 'tables/settings.dart';

part 'database.g.dart';

// TODO(photoid): Replace NativeDatabase with encrypted_drift once key
// management is finalized (see PRD §5.6).
@DriftDatabase(
  tables: [EditHistory, Purchases, Settings, Accounts],
  daos: [EditHistoryDao, PurchasesDao, SettingsDao, AccountsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          // Future schema migrations go here. See migrations/README.md.
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}photoid.sqlite');
    return NativeDatabase.createInBackground(file);
  });
}
