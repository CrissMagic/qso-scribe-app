import 'dart:convert';
import 'dart:typed_data';

// FFmpeg SBC of a generated 1 kHz tone. See docs/vrn76-qa.md.
final vrn76Tone = base64Decode(
  'nHEMxrh1RUR+2A2E2I2zLgU20W3E3o040U3E3o040U2ccQzqsQAAAMbuoTjBWcbuoTjBWcbuoTjB'
  'WcbuoTjBWZxxDOqxAAAAxu6hOMFZxu6hOMFZxu6hOMFZxu6hOMFZnHEM6rEAAADG7qE4wVnG7qE4'
  'wVnG7qE4wVnG7qE4wVmccQzqsQAAAMbuoTjBWcbuoTjBWcbuoTjBWcbuoTjBWZxxDOqxAAAAxu6h'
  'OMFZxu6hOMFZxu6hOMFZxu6hOMFZnHEM6rEAAADG7qE4wVnG7qE4wVnG7qE4wVnG7qE4wVmccQzq'
  'sQAAAMbuoTjBWcbuoTjBWcbuoTjBWcbuoTjBWZxxDOqxAAAAxu6hOMFZxu6hOMFZxu6hOMFZxu6h'
  'OMFZnHEM6rEAAADG7qE4wVnG7qE4wVnG7qE4wVnG7qE4wVmccQzqsQAAAMbuoTjBWcbuoTjBWcbu'
  'oTjBWcbuoTjBWZxxDOqxAAAAxu6hOMFZxu6hOMFZxu6hOMFZxu6hOMFZnHEM6rEAAADG7qE4wVnG'
  '7qE4wVnG7qE4wVnG7qE4wVmccQzqsQAAAMbuoTjBWcbuoTjBWcbuoTjBWcbuoTjBWZxxDOqxAAAA'
  'xu6hOMFZxu6hOMFZxu6hOMFZxu6hOMFZnHEM6rEAAADG7qE4wVnG7qE4wVnG7qE4wVnG7qE4wVk=',
);

Uint8List aocFrame(int type, List<int> audio) => Uint8List.fromList([
  0x7e,
  type,
  for (final byte in audio)
    if (byte == 0x7d || byte == 0x7e) ...[0x7d, byte ^ 0x20] else byte,
  0x7e,
]);
