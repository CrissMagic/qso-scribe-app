import 'qso_radio.dart';

/// Frequencies are in MHz. A band can be known even when frequency is unknown.
class SatelliteLink {
  const SatelliteLink({
    this.frequency = '',
    this.band = '',
    this.mode = '',
    this.submode = '',
  });

  final String frequency;
  final String band;
  final String mode;
  final String submode;

  static final _frequency = RegExp(r'^\d+(?:\.\d+)?$');
  static final modePattern = RegExp(r'^[A-Z0-9][A-Z0-9_+/-]*$');

  static bool acceptsFrequency(String text) {
    if (text.isEmpty) return true;
    final value = double.tryParse(text);
    return _frequency.hasMatch(text) &&
        value != null &&
        value.isFinite &&
        value > 0;
  }

  String get effectiveBand =>
      adifBandForFrequency(double.tryParse(frequency) ?? 0) ?? band;

  (String, String, String, String) get values =>
      (frequency, effectiveBand, mode, submode);

  factory SatelliteLink.fromJson(Object? value) {
    if (value is! Map) return const SatelliteLink();
    return SatelliteLink(
      frequency: _text(value['frequency']),
      band: _text(value['band']),
      mode: _text(value['mode']),
      submode: _text(value['submode']),
    );
  }

  Map<String, String> toJson() => {
    'frequency': frequency,
    'band': band,
    'mode': mode,
    'submode': submode,
  };
}

class SatelliteContact {
  const SatelliteContact({
    this.name = '',
    this.uplink = const SatelliteLink(),
    this.downlink = const SatelliteLink(),
    this.bandCode = '',
    this.edited = false,
  });

  final String name;
  final SatelliteLink uplink;
  final SatelliteLink downlink;
  final String bandCode;
  final bool edited;

  Object get radioSetup => (name, bandCode, uplink.values, downlink.values);

  // Standard SAT_NAME is an ADIF String and has no international variant.
  static final namePattern = RegExp(r'^[\x20-\x7e]*$');

  static SatelliteContact? fromJson(Object? value) {
    // Earlier test builds used a flat metadata shape. Leave those rows with
    // their original radio fields and let the repository retain the raw value.
    if (value is! Map ||
        (value['uplink'] is! Map && value['downlink'] is! Map)) {
      return null;
    }
    return SatelliteContact(
      name: _text(value['name']),
      uplink: SatelliteLink.fromJson(value['uplink']),
      downlink: SatelliteLink.fromJson(value['downlink']),
      bandCode: _text(value['bandCode']),
      edited: value['edited'] == true,
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'uplink': uplink.toJson(),
    'downlink': downlink.toJson(),
    if (bandCode.isNotEmpty) 'bandCode': bandCode,
    if (edited) 'edited': true,
  };
}

String _text(Object? value) => value is String ? value : '';
