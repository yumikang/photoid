import 'package:drift/drift.dart';

class EditHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sourcePath => text()();
  TextColumn get outputPath => text()();
  TextColumn get thumbnailPath => text().nullable()();
  TextColumn get preset => text()();
  TextColumn get paramsJson => text()();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}
