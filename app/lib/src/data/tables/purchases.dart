import 'package:drift/drift.dart';

class Purchases extends Table {
  TextColumn get id => text()();
  TextColumn get productId => text()();
  TextColumn get platform => text()();
  TextColumn get transactionId => text()();
  TextColumn get receiptHash => text()();
  DateTimeColumn get purchasedAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime().nullable()();
  TextColumn get status => text()();

  @override
  Set<Column> get primaryKey => {id};
}
