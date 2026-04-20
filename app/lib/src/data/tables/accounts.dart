import 'package:drift/drift.dart';

class Accounts extends Table {
  TextColumn get userId => text()();
  TextColumn get provider => text()();
  TextColumn get providerUserId => text()();
  TextColumn get email => text().nullable()();
  TextColumn get displayName => text().nullable()();
  DateTimeColumn get linkedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {userId};
}
