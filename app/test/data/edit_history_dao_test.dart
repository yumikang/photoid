import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photoid/src/data/database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('insert then listActive returns non-deleted rows', () async {
    final id = await db.editHistoryDao.insertEntry(
      EditHistoryCompanion.insert(
        sourcePath: '/tmp/src.jpg',
        outputPath: '/tmp/out.jpg',
        preset: 'kr_passport',
        paramsJson: '{"scale":1.0}',
      ),
    );
    expect(id, greaterThan(0));

    final active = await db.editHistoryDao.listActive();
    expect(active, hasLength(1));
    expect(active.single.preset, 'kr_passport');

    await db.editHistoryDao.softDelete(id);
    final afterDelete = await db.editHistoryDao.listActive();
    expect(afterDelete, isEmpty);
  });

  test('watchActive emits updates on insert', () async {
    final stream = db.editHistoryDao.watchActive();
    final emissions = <int>[];
    final sub = stream.listen((rows) => emissions.add(rows.length));

    await db.editHistoryDao.insertEntry(
      EditHistoryCompanion.insert(
        sourcePath: '/tmp/a.jpg',
        outputPath: '/tmp/a_out.jpg',
        preset: 'jp_visa',
        paramsJson: '{}',
      ),
    );
    await db.editHistoryDao.insertEntry(
      EditHistoryCompanion.insert(
        sourcePath: '/tmp/b.jpg',
        outputPath: '/tmp/b_out.jpg',
        preset: 'us_visa',
        paramsJson: '{}',
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();

    expect(emissions.last, 2);
  });
}
