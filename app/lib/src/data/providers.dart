import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'daos/accounts_dao.dart';
import 'daos/edit_history_dao.dart';
import 'daos/purchases_dao.dart';
import 'daos/settings_dao.dart';
import 'database.dart';

final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final editHistoryDaoProvider = Provider<EditHistoryDao>(
  (ref) => ref.watch(dbProvider).editHistoryDao,
);

final purchasesDaoProvider = Provider<PurchasesDao>(
  (ref) => ref.watch(dbProvider).purchasesDao,
);

final settingsDaoProvider = Provider<SettingsDao>(
  (ref) => ref.watch(dbProvider).settingsDao,
);

final accountsDaoProvider = Provider<AccountsDao>(
  (ref) => ref.watch(dbProvider).accountsDao,
);
