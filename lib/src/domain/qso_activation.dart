enum FieldProgram {
  pota,
  sota;

  String get label => name.toUpperCase();

  String get example => switch (this) {
    pota => 'US-0005',
    sota => 'G/LD-003',
  };

  String normalizeReference(String value) {
    final trimmed = value.trim().toUpperCase();
    return this == pota
        ? trimmed.split(',').map((park) => park.trim()).join(',')
        : trimmed;
  }

  bool acceptsReference(String value) {
    final normalized = normalizeReference(value);
    return normalized.isEmpty ||
        switch (this) {
          pota => normalized.split(',').every(_park.hasMatch),
          sota => _summit.hasMatch(normalized),
        };
  }
}

final _park = RegExp(r'^[A-Z0-9]{1,4}-[0-9]{4,5}(?:@[A-Z]{2}-[A-Z0-9]{1,3})?$');
final _summit = RegExp(r'^[A-Z0-9]{1,6}/[A-Z]{2}-[0-9]{3}$');

class StationActivation {
  const StationActivation(
    this.program, {
    this.reference,
    this.number,
    this.callsign,
  });

  final FieldProgram program;
  final String? reference;
  final String? number;
  final String? callsign;

  Map<String, String> toJson() => {
    'program': program.name,
    'reference': ?reference,
    'number': ?number,
    'callsign': ?callsign,
  };

  static StationActivation? fromJson(Object? value) {
    if (value == null) return null;
    final map = value as Map;
    return StationActivation(
      FieldProgram.values.byName(map['program'] as String),
      reference: map['reference'] as String?,
      number: map['number'] as String?,
      callsign: map['callsign'] as String?,
    );
  }
}
