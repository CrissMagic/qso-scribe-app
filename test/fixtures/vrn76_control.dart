import 'dart:typed_data';

// Synthetic values serialized with benlink c4b9d221's GaiaFrame, Message,
// DevInfo, StatusExt, Settings, RfCh and PowerStatus models.
// A quiet receiver on memory 20, with different RX/TX frequencies and 0% power.
// The device-info reply includes two trailing extension bytes, as seen when
// the alternate documented N76 product reports its capabilities.
const vrn76QuietReplies = {
  'info': 'ff 01 00 0d 00 02 80 04 00 01 01 03 03 09 30 c4 2a 40 20 00 00',
  'status': 'ff 01 00 05 00 02 80 14 00 80 30 00 44',
  'settings':
      'ff 01 00 17 00 02 80 0a 00 30 00 00 00 00 00 00 00 00 10 00 00 00 '
      '00 00 00 00 00 00 00 00 00',
  'channel':
      'ff 01 00 1a 00 02 80 0d 00 13 19 d6 e0 34 1a 23 2b 74 00 00 00 00 '
      '01 00 46 69 78 74 75 72 65 00 00 00',
  'batteryPercent': 'ff 01 00 04 00 02 80 05 00 00 04 00',
};

Uint8List vrn76Wire(String hex) => Uint8List.fromList(
  hex.split(' ').map((byte) => int.parse(byte, radix: 16)).toList(),
);
