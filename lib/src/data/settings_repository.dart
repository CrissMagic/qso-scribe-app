import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/app_models.dart';
import '../domain/cloud_usage.dart';
import 'app_database.dart';
import 'model_codec.dart';

class SettingsRepository {
  SettingsRepository(this._database);

  final AppDatabase _database;

  Future<AppSettings> loadSettings() async {
    final values = await _loadSettingsMap();
    return AppSettings(
      localeMode: decodeLocaleMode(values['localeMode']),
      transcriptionMode:
          values['transcriptionMode'] == null &&
              values['setupCompleted'] != 'true'
          ? TranscriptionMode.recordOnly
          : decodeTranscriptionMode(values['transcriptionMode']),
      failureHandling: decodeFailureHandling(values['failureHandling']),
      audioRetentionPolicy: decodeAudioRetentionPolicy(
        values['audioRetentionPolicy'],
      ),
      checkUpdatesOnStartup: values['checkUpdatesOnStartup'] != 'false',
      callsign: values['callsign'] ?? '',
      qth: values['qth'] ?? '',
    );
  }

  Future<bool> loadSetupCompleted() async {
    final values = await _loadSettingsMap();
    return values['setupCompleted'] == 'true';
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _saveMany({
      'localeMode': encodeLocaleMode(settings.localeMode),
      'transcriptionMode': encodeTranscriptionMode(settings.transcriptionMode),
      'failureHandling': encodeFailureHandling(settings.failureHandling),
      'audioRetentionPolicy': encodeAudioRetentionPolicy(
        settings.audioRetentionPolicy,
      ),
      'checkUpdatesOnStartup': settings.checkUpdatesOnStartup.toString(),
      'callsign': settings.callsign,
      'qth': settings.qth,
    });
  }

  Future<void> saveCallsign(String callsign) async {
    await _saveSetting('callsign', callsign);
  }

  Future<String> loadQrzApiKey() async {
    final values = await _loadSettingsMap();
    return values['qrzApiKey'] ?? '';
  }

  Future<void> saveQrzApiKey(String apiKey) async {
    await _saveSetting('qrzApiKey', apiKey.trim());
  }

  Future<List<StationEquipment>> loadEquipment() async {
    final values = await _loadSettingsMap();
    final json = values['stationEquipment'];
    if (json == null || json.isEmpty) {
      return const [];
    }
    try {
      final list = jsonDecode(json) as List<Object?>;
      return list.whereType<Map<String, Object?>>().map((item) {
        return StationEquipment(
          name: item['name'] as String? ?? '',
          antenna: item['antenna'] as String? ?? '',
          powerOptions:
              (item['powerOptions'] as List<Object?>?)
                  ?.whereType<String>()
                  .toList() ??
              const [],
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveEquipment(List<StationEquipment> equipment) async {
    final json = jsonEncode([
      for (final eq in equipment)
        {
          'name': eq.name,
          'antenna': eq.antenna,
          'powerOptions': eq.powerOptions,
        },
    ]);
    await _saveSetting('stationEquipment', json);
  }

  Future<void> saveSetupCompleted(bool completed) async {
    await _saveSetting('setupCompleted', completed.toString());
  }

  Future<List<StationParameters>> loadStationProfiles() async {
    final settings = await _loadSettingsMap();
    return (jsonDecode(settings['stationProfiles'] ?? '[]') as List)
        .map(StationParameters.fromJson)
        .toList();
  }

  Future<void> saveStationProfiles(List<StationParameters> profiles) =>
      _saveSetting('stationProfiles', jsonEncode(profiles));

  Future<bool> loadStationKeepAwake() async =>
      (await _loadSettingsMap())['stationKeepAwake'] == 'true';

  Future<void> saveStationKeepAwake(bool enabled) =>
      _saveSetting('stationKeepAwake', enabled.toString());

  Future<bool> loadCockpitDaylight() async =>
      (await _loadSettingsMap())['cockpitDaylight'] == 'true';

  Future<void> saveCockpitDaylight(bool enabled) =>
      _saveSetting('cockpitDaylight', enabled.toString());

  Future<({bool simulated, bool match})> loadRadioStyle() async {
    final values = await _loadSettingsMap();
    return (
      simulated: values['radioSimulated'] == 'true',
      match: values['radioMatch'] == 'true',
    );
  }

  Future<void> saveRadioStyle(({bool simulated, bool match}) style) =>
      _saveMany({
        'radioSimulated': style.simulated.toString(),
        'radioMatch': style.match.toString(),
      });

  Future<Set<String>> loadVrn76HiddenFields() async {
    final values = await _loadSettingsMap();
    const prefix = 'vrn76Display.';
    return {
      for (final field in const ['number', 'name', 'updated'])
        if (!values.containsKey('$prefix$field')) field,
      for (final entry in values.entries)
        if (entry.key.startsWith(prefix) && entry.value == 'false')
          entry.key.substring(prefix.length),
    };
  }

  Future<void> setVrn76FieldVisible(String field, bool visible) =>
      _saveSetting('vrn76Display.$field', visible.toString());

  Future<({bool wifiOnly, bool paused})> loadCloudBackfillPolicy() async {
    final values = await _loadSettingsMap();
    return (
      wifiOnly: values['cloudBackfillWifiOnly'] == 'true',
      paused: values['cloudBackfillPaused'] == 'true',
    );
  }

  Future<void> saveCloudBackfillWifiOnly(bool value) =>
      _saveSetting('cloudBackfillWifiOnly', value.toString());

  Future<void> saveCloudBackfillPaused(bool value) =>
      _saveSetting('cloudBackfillPaused', value.toString());

  Future<Map<UsageCurrency, double>> loadMonthlyCloudBudgets() async {
    final values = await _loadSettingsMap();
    return {
      for (final currency in UsageCurrency.values)
        if (double.tryParse(values['cloudBudget_${currency.name}'] ?? '')
            case final double amount when amount.isFinite && amount > 0)
          currency: amount,
    };
  }

  Future<void> saveMonthlyCloudBudgets(Map<UsageCurrency, double?> amounts) =>
      _saveMany({
        for (final entry in amounts.entries)
          'cloudBudget_${entry.key.name}': entry.value?.toString() ?? '',
      });

  Future<Map<UsageCurrency, String>> loadCloudBudgetReminders() async {
    final values = await _loadSettingsMap();
    return {
      for (final currency in UsageCurrency.values)
        if (values['cloudBudgetReminder_${currency.name}']
            case final String month)
          currency: month,
    };
  }

  Future<void> rememberCloudBudgetReminder(
    UsageCurrency currency,
    String month,
  ) => _saveSetting('cloudBudgetReminder_${currency.name}', month);

  Future<Map<String, String>> _loadSettingsMap() async {
    final db = await _database.instance;
    final rows = await db.query('app_settings');
    return {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
  }

  Future<void> _saveMany(Map<String, String> values) async {
    final db = await _database.instance;
    await db.transaction((txn) async {
      for (final entry in values.entries) {
        await _saveSettingWithDatabase(txn, entry.key, entry.value);
      }
    });
  }

  Future<void> _saveSetting(String key, String value) async {
    final db = await _database.instance;
    await _saveSettingWithDatabase(db, key, value);
  }

  Future<void> _saveSettingWithDatabase(
    DatabaseExecutor db,
    String key,
    String value,
  ) async {
    await db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
