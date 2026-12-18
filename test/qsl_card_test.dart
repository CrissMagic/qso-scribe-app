import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:qso_scribe_app/src/data/adif_codec.dart';
import 'package:qso_scribe_app/src/domain/app_models.dart';
import 'package:qso_scribe_app/src/domain/qso_qsl.dart';
import 'package:qso_scribe_app/src/services/qsl_card_image.dart';

const qslAdifFixture =
    '<CALL:9>ZZ0TEST/P <STATION_CALLSIGN:6>zz1lab '
    '<QSO_DATE:8>20261218 <TIME_ON:4>1615 <BAND:3>20m '
    '<FREQ:6>14.250 <MODE:3>USB <RST_SENT:2>59 <RST_RCVD:2>47 '
    '<QSL_SENT:1>Y <COMMENT:15>private-fixture <EOR>';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final imported = decodeAdif(utf8.encode(qslAdifFixture)).single.qso!;

  test(
    'only confirmed logs supply a card and reports retain their directions',
    () {
      expect(imported.adifDetails!.stationCallsign, 'ZZ1LAB');
      final card = qslCardData(imported, ' zz1lab ')!;
      expect(card.contact, 'ZZ0TEST/P');
      expect(card.localCall, 'ZZ1LAB');
      expect(card.sent, '59');
      expect(card.received, '47');
      expect(qslUtcDate(card), '2026-12-18');
      expect(qslUtcTime(card), '16:15');
      expect(card.frequency, '14.25');
      expect(card.mode, 'USB');
      expect(
        qslCardData(imported.copyWith(status: LogStatus.exported), 'ZZ1LAB'),
        card,
      );
      expect(qslCardData(imported, ''), isNull);
      expect(qslCardData(imported, 'zz0test/p'), isNull);
      expect(
        qslCardData(imported.copyWith(status: LogStatus.needsReview), 'ZZ1LAB'),
        isNull,
      );
      final incomplete = imported.copyWith(
        frequency: const QsoField(value: ''),
        receivedRst: const QsoField(value: '47', confidence: 0.2),
      );
      expect(unresolvedQslFields(incomplete), [
        QslField.frequency,
        QslField.received,
      ]);
      expect(qslCardData(incomplete, 'ZZ1LAB'), isNull);
      final later = imported.copyWith(
        adifDetails: const AdifDetails(sourceFingerprint: 'fixture'),
        dateTime: QsoField(value: DateTime.parse('2026-12-19T00:15:42+08:00')),
      );
      final converted = qslCardData(later, 'ZZ1LAB')!;
      expect(qslUtcDate(converted), '2026-12-18');
      expect(qslUtcTime(converted), '16:15:42');
    },
  );

  test(
    'explicit ADIF station and reports round trip with their original roles',
    () {
      final adif = toAdifRecord(imported, includeMapDetails: true);
      expect(adif, contains('<STATION_CALLSIGN:6>ZZ1LAB'));
      expect(adif, contains('<RST_SENT:2>59 <RST_RCVD:2>47'));
      expect(adif, isNot(contains('QSL_SENT')));
      expect(toAdifRecord(imported), isNot(contains('STATION_CALLSIGN')));
      final roundTrip = decodeAdif(utf8.encode(adif)).single.qso!;
      expect(roundTrip.adifDetails!.stationCallsign, 'ZZ1LAB');
      expect(roundTrip.adifDetails!.minutePrecision, isTrue);
      expect(qslCardData(roundTrip, 'ZZ1LAB'), qslCardData(imported, 'ZZ1LAB'));
    },
  );

  test(
    'both templates export the exact raster, with print resolution and no EXIF',
    () async {
      final card = qslCardData(
        imported.copyWith(
          callsign: const QsoField(value: 'ZZ0TEST/PORTABLE/VERY-LONG/1'),
        ),
        'ZZ1LAB/PORTABLE/EXTENDED/TESTING/9',
      );
      // A portable callsign can have long components, but no punctuation except /.
      expect(card, isNull);
      final longCard = qslCardData(
        imported.copyWith(
          callsign: const QsoField(
            value: 'ZZ0TEST/PORTABLE/VERYLONGCALLSIGN/1',
          ),
        ),
        'ZZ1LAB/PORTABLE/EXTENDED/TESTING/9',
      )!;
      for (final template in QslTemplate.values) {
        final image = await renderQslCard(longCard, template);
        final png = await encodeQslPng(image);
        final dimensions = ByteData.sublistView(png);
        expect(dimensions.getUint32(16), 1654);
        expect(dimensions.getUint32(20), 1063);

        final chunks = <String, ByteData>{};
        var offset = 8;
        while (offset < png.length) {
          final size = dimensions.getUint32(offset);
          final type = ascii.decode(png.sublist(offset + 4, offset + 8));
          if (type != 'IDAT') {
            expect(chunks.containsKey(type), isFalse);
            chunks[type] = ByteData.sublistView(
              png,
              offset + 8,
              offset + 8 + size,
            );
          }
          offset += size + 12;
        }
        expect(chunks.keys, isNot(contains('eXIf')));
        expect(chunks.keys, isNot(contains('iTXt')));
        final density = chunks['pHYs']!;
        expect(density.getUint32(0), 11811);
        expect(density.getUint32(4), 11811);
        expect(density.getUint8(8), 1);
        expect(image.width / 11811 * 1000, closeTo(140, 0.05));
        expect(image.height / 11811 * 1000, closeTo(90, 0.05));
        final decoder = await ui.instantiateImageCodec(png);
        final preview = (await decoder.getNextFrame()).image;
        expect(
          (await preview.toByteData())!.buffer.asUint8List(),
          (await image.toByteData())!.buffer.asUint8List(),
        );
        preview.dispose();
        decoder.dispose();
        image.dispose();
      }
    },
  );
}
