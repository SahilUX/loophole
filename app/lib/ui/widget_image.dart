// Draws the home-screen widget straight onto a canvas and returns a PNG (Android shows it in an ImageView).
// Redesign D14: black, with the recovery number in amber. A picture can't follow the phone's theme, so it has
// one look. Before the first reading it says so and draws no zero.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'brand.dart';

Future<Uint8List> renderWidgetPng({
  required int? battery,
  required bool charging,
  required String batteryLeft,
  required int? hr,
  required int? recovery,
  required String status,
  bool connected = true,
  double w = 1080,
  double h = 520,
}) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, Rect.fromLTWH(0, 0, w, h));
  final s = h / 520; // scale
  const grey = Color(0xFFBDBDBD);

  c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(64 * s)),
    Paint()..color = Brand.black,
  );

  TextPainter paint(
    String t,
    Offset at,
    TextStyle style, {
    bool right = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, right ? at - Offset(tp.width, 0) : at);
    return tp;
  }

  TextStyle display(double size, Color color) =>
      Txt.display(size * s, color: color);
  TextStyle text(double size, Color color, [FontWeight wt = FontWeight.w600]) =>
      Txt.text(size * s, weight: wt, color: color, height: 1.2);

  // Header: the name, and a chip for the link (lime when connected, #111 text on it).
  paint(
    'Loophole',
    Offset(56 * s, 44 * s),
    text(34, Brand.white, FontWeight.w800),
  );
  final chip = TextPainter(
    text: TextSpan(
      text: connected ? 'Connected' : 'Offline',
      style: text(
        26,
        connected ? Brand.onAccent : Brand.white,
        FontWeight.w700,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final chipRect = RRect.fromRectAndRadius(
    Rect.fromLTWH(
      w - 56 * s - chip.width - 40 * s,
      40 * s,
      chip.width + 40 * s,
      52 * s,
    ),
    Radius.circular(26 * s),
  );
  c.drawRRect(
    chipRect,
    Paint()..color = connected ? Brand.lime : const Color(0xFF2C2C2C),
  );
  chip.paint(c, Offset(chipRect.left + 20 * s, chipRect.top + 10 * s));

  final empty = battery == null && hr == null && recovery == null;
  if (empty) {
    paint('No data yet', Offset(56 * s, 170 * s), display(110, Brand.amber));
    paint(
      'Open Loophole to sync your ring.',
      Offset(56 * s, 300 * s),
      text(32, Brand.white),
    );
  } else {
    final cols = [56 * s, w * 0.38, w * 0.69];
    final cells = [
      (
        recovery == null ? '–' : '$recovery',
        '',
        'Recovery',
        'experimental',
        Brand.amber,
      ),
      (
        hr == null ? '–' : '$hr',
        'bpm',
        'Heart rate',
        'last reading',
        Brand.white,
      ),
      (
        battery == null ? '–' : '$battery',
        battery == null ? '' : '%',
        charging ? 'Charging' : 'Battery',
        batteryLeft,
        Brand.white,
      ),
    ];
    for (final (i, (value, unit, label, note, color)) in cells.indexed) {
      final x = cols[i];
      final v = paint(value, Offset(x, 150 * s), display(150, color));
      if (unit.isNotEmpty) {
        paint(
          unit,
          Offset(x + v.width + 8 * s, 238 * s),
          text(32, color, FontWeight.w700),
        );
      }
      paint(label, Offset(x, 312 * s), text(32, Brand.white, FontWeight.w800));
      paint(note, Offset(x, 354 * s), text(26, grey));
    }
  }
  paint(status, Offset(56 * s, h - 76 * s), text(24, grey, FontWeight.w500));

  final img = await rec.endRecording().toImage(w.round(), h.round());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}
