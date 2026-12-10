// Renders every screen and drawer in light and dark, on a phone and a wide window, with demo readings.
// A layout overflow or a thrown error fails the test. It proves the screens build, not that they look right.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/ui/components.dart';
import 'package:loophole/demo.dart';
import 'package:loophole/main.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:loophole/ui/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(
  WidgetTester t, {
  required String scene,
  required Brightness b,
  Size size = const Size(393, 852),
}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.platformBrightnessTestValue = b;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  final ring = RingController();
  seedDemo(ring, scene: scene);
  await t.pumpWidget(LoopholeApp(ring: ring, appearance: Appearance()));
  await t.pump(const Duration(milliseconds: 300));
}

// The link chip pulses while connecting, so never wait for everything to stop.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _sheet(WidgetTester t, Finder open) async {
  await t.ensureVisible(open.first);
  await _settle(t);
  await t.tap(open.first);
  await _settle(t);
  expect(find.text('Done'), findsOneWidget);
  await t.tap(find.text('Done'));
  await _settle(t);
}

void main() {
  setUpAll(() async {
    // Real glyph widths: the test font draws every character as a square as wide as it is tall.
    final archivo = File('assets/fonts/Archivo.ttf').readAsBytes();
    await (FontLoader('Archivo')
          ..addFont(archivo.then((b) => ByteData.sublistView(b))))
        .load();
  });

  for (final b in Brightness.values) {
    for (final size in const [Size(393, 852), Size(320, 640), Size(951, 669)]) {
      testWidgets('every tab and drawer builds: ${b.name}, $size', (t) async {
        await _pump(t, scene: 'full', b: b, size: size);
        expect(find.textContaining('Recovery'), findsWidgets);
        await _sheet(t, find.bySemanticsLabel(RegExp('^HRV:')));
        await _sheet(t, find.bySemanticsLabel('About the recovery score'));
        await _sheet(t, find.text('Breathwork'));
        await _sheet(t, find.bySemanticsLabel(RegExp('^Ring battery details')));

        await t.tap(find.text('Sleep').last);
        await _settle(t);
        expect(find.text('Time asleep'), findsOneWidget);
        await _sheet(t, find.text('Heart rate overnight'));
        await _sheet(t, find.text('All nights'));
        await _sheet(t, find.text('How sleep is estimated'));

        await t.tap(find.text('Trends').last);
        await _settle(t);
        await _sheet(t, find.text('Overnight HRV'));
        await t.tap(find.text('30 d'));
        await _settle(t);

        await t.tap(find.text('Ring').last);
        await _settle(t);
        await _sheet(t, find.text('Ring activity'));
        await _sheet(t, find.text('About Loophole'));
        await t.ensureVisible(find.text('Forget this ring'));
        await _settle(t);
        await t.tap(find.text('Forget this ring'));
        await _settle(t);
        expect(find.text('Forget this ring?'), findsOneWidget);
        await t.tap(find.text('Cancel'));
        await _settle(t);
      });
    }

    for (final scene in ['empty', 'learning', 'lost', 'pair']) {
      testWidgets('$scene builds: ${b.name}', (t) async {
        await _pump(t, scene: scene, b: b);
        if (scene == 'pair') {
          await t.pump(const Duration(seconds: 2));
          expect(find.text('Find your ring').hitTestable(), findsOneWidget);
          // The one CTA is pinned at the bottom of the screen.
          final cta = t.getRect(find.text('Use this ring'));
          expect(cta.center.dy, greaterThan(852 * 0.8));
          // The ring glyph keeps its size inside the list.
          final glyph = t.getSize(
            find.descendant(of: find.byType(RingGlyph), matching: find.byType(CustomPaint)),
          );
          expect(glyph, const Size.square(56));
          return;
        }
        for (final tab in ['Sleep', 'Trends', 'Ring']) {
          await t.tap(find.text(tab).last);
          await _settle(t);
        }
      });
    }
  }
}
