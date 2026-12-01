import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'schema.dart';

/// Opens the app's SQLite database (sqflite, plain SQL).
///
/// [factory] and [path] let tests use an in-memory database on the laptop
/// (sqflite_common_ffi) instead of a phone.
class LocalDb {
  static const fileName = 'speakright.db';

  static Future<Database> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), fileName);
    return f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        // Foreign keys are OFF by default in SQLite; ON makes
        // "delete session -> delete its turns" work (ON DELETE CASCADE).
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          final batch = db.batch();
          for (final sql in [...schemaV1, ...schemaV2]) {
            batch.execute(sql);
          }
          await batch.commit(noResult: true);
        },
        // Existing installs: run each missing version's plain-SQL steps in order, so
        // saved interviews are kept.
        onUpgrade: (db, from, to) async {
          final batch = db.batch();
          if (from < 2) {
            for (final sql in schemaV2) {
              batch.execute(sql);
            }
          }
          await batch.commit(noResult: true);
        },
      ),
    );
  }
}
