import 'package:sqflite/sqflite.dart';

import '../domain/qso_qsl.dart';
import 'app_database.dart';

class QslTrackingRepository {
  QslTrackingRepository(this._database);

  final AppDatabase _database;

  Future<QslTracking> find(String id) async =>
      _find(await _database.instance, id);

  Future<QslTracking> _find(DatabaseExecutor db, String id) async {
    final rows = await db.query(
      'qsl_tracking',
      where: 'qso_id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return emptyQslTracking;
    final row = rows.single;
    return (
      outgoing: QslOutgoing.values.byName(row['outgoing'] as String),
      incoming: QslIncoming.values.byName(row['incoming'] as String),
    );
  }

  /// Save both directions atomically and reject a stale editor.
  Future<bool> save(
    String id, {
    required QslTracking previous,
    required QslTracking next,
  }) async {
    final db = await _database.instance;
    return db.transaction((txn) async {
      final logs = await txn.query(
        'qso_logs',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [id],
      );
      if (logs.isEmpty || await _find(txn, id) != previous) return false;
      if (next == previous) return true;
      final directions = {
        'outgoing': next.outgoing.name,
        'incoming': next.incoming.name,
      };
      // Keep existing rows intact apart from the two app-managed fields.
      final updated = await txn.update(
        'qsl_tracking',
        directions,
        where: 'qso_id = ?',
        whereArgs: [id],
      );
      if (updated == 0) {
        await txn.insert('qsl_tracking', {'qso_id': id, ...directions});
      }
      return true;
    });
  }
}
