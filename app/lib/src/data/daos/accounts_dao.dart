import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/accounts.dart';

part 'accounts_dao.g.dart';

@DriftAccessor(tables: [Accounts])
class AccountsDao extends DatabaseAccessor<AppDatabase>
    with _$AccountsDaoMixin {
  AccountsDao(super.db);

  Future<void> upsert(AccountsCompanion row) =>
      into(accounts).insertOnConflictUpdate(row);

  Future<Account?> findByUserId(String userId) =>
      (select(accounts)..where((t) => t.userId.equals(userId)))
          .getSingleOrNull();

  Future<List<Account>> listAll() => select(accounts).get();

  Stream<List<Account>> watchAll() => select(accounts).watch();

  Stream<Account?> watchByUserId(String userId) {
    return (select(accounts)..where((t) => t.userId.equals(userId)))
        .watchSingleOrNull();
  }

  Future<int> unlink(String userId) =>
      (delete(accounts)..where((t) => t.userId.equals(userId))).go();
}
