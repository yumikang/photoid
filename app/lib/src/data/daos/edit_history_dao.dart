import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/edit_history.dart';

part 'edit_history_dao.g.dart';

@DriftAccessor(tables: [EditHistory])
class EditHistoryDao extends DatabaseAccessor<AppDatabase>
    with _$EditHistoryDaoMixin {
  EditHistoryDao(super.db);

  Future<int> insertEntry(EditHistoryCompanion entry) =>
      into(editHistory).insert(entry);

  Future<EditHistoryData?> findById(int id) =>
      (select(editHistory)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<EditHistoryData>> listActive() {
    return (select(editHistory)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  Stream<List<EditHistoryData>> watchActive() {
    return (select(editHistory)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<EditHistoryData?> watchById(int id) {
    return (select(editHistory)..where((t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Future<int> softDelete(int id) {
    return (update(editHistory)..where((t) => t.id.equals(id))).write(
      EditHistoryCompanion(deletedAt: Value(DateTime.now())),
    );
  }

  Future<int> hardDelete(int id) =>
      (delete(editHistory)..where((t) => t.id.equals(id))).go();
}
