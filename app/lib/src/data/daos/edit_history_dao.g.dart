// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'edit_history_dao.dart';

// ignore_for_file: type=lint
mixin _$EditHistoryDaoMixin on DatabaseAccessor<AppDatabase> {
  $EditHistoryTable get editHistory => attachedDatabase.editHistory;
  EditHistoryDaoManager get managers => EditHistoryDaoManager(this);
}

class EditHistoryDaoManager {
  final _$EditHistoryDaoMixin _db;
  EditHistoryDaoManager(this._db);
  $$EditHistoryTableTableManager get editHistory =>
      $$EditHistoryTableTableManager(_db.attachedDatabase, _db.editHistory);
}
