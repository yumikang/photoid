import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/purchases.dart';

part 'purchases_dao.g.dart';

@DriftAccessor(tables: [Purchases])
class PurchasesDao extends DatabaseAccessor<AppDatabase>
    with _$PurchasesDaoMixin {
  PurchasesDao(super.db);

  Future<void> upsert(PurchasesCompanion row) =>
      into(purchases).insertOnConflictUpdate(row);

  Future<Purchase?> findById(String id) =>
      (select(purchases)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<Purchase>> activeSubscriptions() {
    final now = DateTime.now();
    return (select(purchases)
          ..where(
            (t) =>
                t.status.equals('active') &
                (t.expiresAt.isNotNull() & t.expiresAt.isBiggerThanValue(now)),
          ))
        .get();
  }

  Stream<List<Purchase>> watchActiveSubscriptions() {
    final now = DateTime.now();
    return (select(purchases)
          ..where(
            (t) =>
                t.status.equals('active') &
                (t.expiresAt.isNotNull() & t.expiresAt.isBiggerThanValue(now)),
          ))
        .watch();
  }

  Stream<List<Purchase>> watchAll() => select(purchases).watch();
}
