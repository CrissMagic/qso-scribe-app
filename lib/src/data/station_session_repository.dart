import 'dart:convert';

import '../domain/app_models.dart';
import 'app_database.dart';
import 'model_codec.dart';

class StationSessionRepository {
  StationSessionRepository(this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final DateTime Function() _clock;

  Future<List<StationSession>> list() async {
    final db = await _database.instance;
    final rows = await db.query('station_sessions', orderBy: 'started_at DESC');
    return [
      for (final row in rows)
        StationSession(
          id: row['id'] as String,
          startedAt: DateTime.parse(row['started_at'] as String),
          endedAt: DateTime.tryParse(row['ended_at'] as String? ?? ''),
          parameters: StationParameters.fromJson(
            jsonDecode(row['parameters'] as String),
          ),
          allowCloud: row['allow_cloud'] == 1,
        ),
    ];
  }

  Future<StationSession> start(
    StationParameters parameters, {
    required bool allowCloud,
  }) async {
    final db = await _database.instance;
    final time = _clock().toUtc();
    final session = StationSession(
      id: newLocalId('station'),
      startedAt: time,
      parameters: parameters,
      allowCloud: allowCloud && parameters.contest == null,
    );
    await db.insert('station_sessions', {
      'id': session.id,
      'started_at': time.toIso8601String(),
      'parameters': jsonEncode(parameters),
      'allow_cloud': session.allowCloud ? 1 : 0,
    });
    return session;
  }

  Future<void> updateParameters(String id, StationParameters parameters) async {
    final db = await _database.instance;
    await db.update(
      'station_sessions',
      {'parameters': jsonEncode(parameters)},
      where: 'id = ? AND ended_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<void> end(String id) async {
    final db = await _database.instance;
    await db.update(
      'station_sessions',
      {'ended_at': _clock().toUtc().toIso8601String()},
      where: 'id = ? AND ended_at IS NULL',
      whereArgs: [id],
    );
  }
}
