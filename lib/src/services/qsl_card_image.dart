import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../l10n/generated/app_localizations.dart';
import '../domain/qso_qsl.dart';

const qslPixelWidth = 1654;
const qslPixelHeight = 1063;
const qslPhotoMaxBytes = 20 * 1024 * 1024;
const _pixelsPerMetre = 11811; // 300 dpi in PNG's pHYs unit.
const _cardSize = Size(700, 450); // 5 layout units per mm.
const _heroSize = Size(292, 184);

enum QslTemplate {
  zh,
  en;

  AppLocalizations get labels => lookupAppLocalizations(Locale(name));
}

String qslUtcDate(QslCardData data) =>
    data.utc.toIso8601String().split('T').first;

String qslUtcTime(QslCardData data) => data.utc
    .toIso8601String()
    .split('T')
    .last
    .substring(0, data.minutePrecision ? 5 : 8);

Future<ui.Image> readQslPhoto(File file) async {
  // Read a bounded amount even if the file changes after selection.
  final source = await file.open();
  late final Uint8List bytes;
  try {
    bytes = await source.read(qslPhotoMaxBytes + 1);
  } finally {
    await source.close();
  }
  if (bytes.isEmpty || bytes.length > qslPhotoMaxBytes) {
    throw const FormatException('qsl_photo_size');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final width = descriptor.width;
      final height = descriptor.height;
      final ratio = math.max(width, height) / math.min(width, height);
      if (ratio > 12 || width * height > 80 * 1000 * 1000) {
        throw const FormatException('qsl_photo_dimensions');
      }
      final scale = math.min(
        1.0,
        math.min(
          3000 / math.max(width, height),
          math.max(700 / width, 450 / height),
        ),
      );
      final codec = await descriptor.instantiateCodec(
        targetWidth: (width * scale).round(),
        targetHeight: (height * scale).round(),
      );
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<ui.Image> renderQslCard(
  QslCardData data,
  QslTemplate template, {
  ui.Image? photo,
}) async {
  final l10n = template.labels;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(qslPixelWidth / _cardSize.width, qslPixelHeight / _cardSize.height);
  final accent = switch (template) {
    QslTemplate.zh => const Color(0xFF087457),
    QslTemplate.en => const Color(0xFF146789),
  };
  const ink = Color(0xFF0F2430);
  const muted = Color(0xFF425965);
  const paper = Color(0xFFF7FAF8);
  const rule = Color(0xFFCCD8D8);
  const white = Color(0xFFF7FBF8);

  void fill(Rect rect, Color color) {
    canvas.drawRect(rect, Paint()..color = color);
  }

  void text(
    String value,
    double x,
    double y,
    double width,
    double fontSize,
    Color color, {
    bool strong = false,
    double tracking = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
          color: color,
          letterSpacing: tracking,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
      locale: Locale(template.name),
    )..layout();
    final scale = math.min(1.0, width / painter.width);
    canvas.save();
    canvas.translate(x, y + (1 - scale) * painter.height / 2);
    canvas.scale(scale);
    painter.paint(canvas, Offset.zero);
    canvas.restore();
    painter.dispose();
  }

  void field(String label, String value, double x, double y, double width) {
    text(label, x, y, width, 15, muted, strong: true, tracking: 0.5);
    text(value, x, y + 20, width, 26, ink, strong: true);
  }

  fill(Offset.zero & _cardSize, paper);
  fill(const Rect.fromLTWH(0, 0, 700, 184), ink);
  final hero = const Offset(408, 0) & _heroSize;
  if (photo != null) {
    fill(hero, const Color(0xFF162D37));
    paintImage(
      canvas: canvas,
      rect: hero,
      image: photo,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
    );
  } else {
    _paintSignal(canvas, hero, accent);
  }
  fill(const Rect.fromLTWH(0, 184, 700, 4), accent);
  text(l10n.qslCardHeading, 25, 25, 360, 22, white, strong: true, tracking: 1);
  text(l10n.qslLocalCall, 25, 74, 360, 16, const Color(0xFFB7E5D7));
  text(data.localCall, 25, 96, 357, 56, white, strong: true);

  text(l10n.qslContactCall, 25, 207, 650, 16, accent, strong: true);
  text(data.contact, 25, 228, 650, 43, ink, strong: true);
  fill(const Rect.fromLTWH(25, 292, 650, 1), rule);
  field(l10n.qslDate, qslUtcDate(data), 25, 305, 158);
  field(l10n.qslTime, qslUtcTime(data), 193, 305, 124);
  field(
    data.satellite ? l10n.satelliteCardTx : l10n.qslFrequency,
    '${data.frequency} MHz',
    327,
    305,
    172,
  );
  field(l10n.qslMode, data.mode, 516, 305, 159);
  fill(const Rect.fromLTWH(25, 364, 650, 1), rule);
  field(l10n.qslSentRst, data.sent, 25, 376, 312);
  field(l10n.qslReceivedRst, data.received, 355, 376, 320);

  final picture = recorder.endRecording();
  try {
    return await picture.toImage(qslPixelWidth, qslPixelHeight);
  } finally {
    picture.dispose();
  }
}

void _paintSignal(Canvas canvas, Rect rect, Color accent) {
  canvas.save();
  canvas.clipRect(rect);
  canvas.drawRect(rect, Paint()..color = accent);
  final grid = Paint()
    ..color = const Color(0x267FE8CB)
    ..strokeWidth = 1;
  for (var step = 0; step < rect.width; step += 24) {
    final x = rect.left + step;
    canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
  }
  for (var step = 20; step < rect.height; step += 24) {
    final y = rect.top + step;
    canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
  }
  final trace = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  for (var line = 0; line < 6; line++) {
    trace.color = const Color(0xFFF5FFF9).withValues(alpha: 0.22 + 0.11 * line);
    final path = Path();
    for (var x = 0; x <= rect.width; x += 2) {
      final distance = (x - rect.width * 0.46) / 61;
      final pulse = math.exp(-distance * distance);
      final y = 58 + line * 14 + 43 * pulse * math.sin(x / 12 + line * 0.5);
      if (x == 0) {
        path.moveTo(rect.left, rect.top + y);
      } else {
        path.lineTo(rect.left + x, rect.top + y);
      }
    }
    canvas.drawPath(path, trace);
  }
  canvas.restore();
}

/// Encode only the composed pixels, with a fresh physical print resolution.
Future<Uint8List> encodeQslPng(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('qsl_png_encode_failed');
  final png = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final resolution = ByteData(21)
    ..setUint32(0, 9)
    ..setUint32(4, 0x70485973) // pHYs
    ..setUint32(8, _pixelsPerMetre)
    ..setUint32(12, _pixelsPerMetre)
    ..setUint8(16, 1); // metres
  final chunk = resolution.buffer.asUint8List();
  var crc = 0xffffffff;
  for (final byte in chunk.sublist(4, 17)) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc >>> 1) ^ (crc.isOdd ? 0xedb88320 : 0);
    }
  }
  resolution.setUint32(17, crc ^ 0xffffffff);
  // PNG signature (8 bytes) and fixed-size IHDR chunk (25 bytes).
  return Uint8List(png.length + chunk.length)
    ..setRange(0, 33, png)
    ..setRange(33, 54, chunk)
    ..setRange(54, png.length + chunk.length, png, 33);
}
