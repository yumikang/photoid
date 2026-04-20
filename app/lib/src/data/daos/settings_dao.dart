import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/settings.dart';

part 'settings_dao.g.dart';

@DriftAccessor(tables: [Settings])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  SettingsDao(super.db);

  Future<SettingEntry?> get(String key) =>
      (select(settings)..where((t) => t.key.equals(key))).getSingleOrNull();

  Future<void> put(String key, String valueJson) {
    return into(settings).insertOnConflictUpdate(
      SettingsCompanion.insert(
        key: key,
        valueJson: valueJson,
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Stream<SettingEntry?> watch(String key) =>
      (select(settings)..where((t) => t.key.equals(key))).watchSingleOrNull();

  Stream<List<SettingEntry>> watchAll() => select(settings).watch();

  Future<int> remove(String key) =>
      (delete(settings)..where((t) => t.key.equals(key))).go();
}
