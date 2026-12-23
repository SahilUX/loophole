import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/demo.dart';
import 'package:loophole/main.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:loophole/screens/ring_screen.dart';
import 'package:loophole/ui/appearance.dart';
import 'package:loophole/ui/brand.dart';
import 'package:loophole/ui/components.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Opens the Ring tab with the phone in [phone] and [saved] as the stored choice.
Future<void> _open(
  WidgetTester t, {
  required Brightness phone,
  String? saved,
}) async {
  SharedPreferences.setMockInitialValues({'appearance': ?saved});
  t.view.physicalSize = const Size(393, 852) * 3;
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.platformBrightnessTestValue = phone;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  final appearance = Appearance();
  await appearance.load();
  final ring = RingController();
  seedDemo(ring, scene: 'full');
  await t.pumpWidget(LoopholeApp(ring: ring, appearance: appearance));
  await _settle(t);
  await t.tap(find.text('Ring').last);
  await _settle(t);
}

Segmented<ThemeMode> _control(WidgetTester t) =>
    t.widget(find.byType(Segmented<ThemeMode>));

Color _ground(WidgetTester t) =>
    Theme.of(t.element(find.byType(RingScreen))).colorScheme.surface;

Future<void> _pick(WidgetTester t, String label) async {
  final segment = find.descendant(
    of: find.byType(Segmented<ThemeMode>),
    matching: find.text(label),
  );
  await t.ensureVisible(segment);
  await _settle(t);
  await t.tap(segment);
  await _settle(t);
}

Future<String?> _saved() async =>
    (await SharedPreferences.getInstance()).getString('appearance');

void main() {
  setUpAll(() async {
    // Real glyph widths: the test font draws every character as a square as wide as it is tall.
    final archivo = File('assets/fonts/Archivo.ttf').readAsBytes();
    await (FontLoader(
      'Archivo',
    )..addFont(archivo.then((b) => ByteData.sublistView(b)))).load();
  });

  testWidgets('System is selected until a choice, and follows the phone live', (
    t,
  ) async {
    await _open(t, phone: Brightness.light);
    expect(_control(t).labels, ['System', 'Light', 'Dark']);
    expect(_control(t).selected, ThemeMode.system);
    expect(_ground(t), Brand.white);

    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _settle(t);
    expect(_control(t).selected, ThemeMode.system);
    expect(_ground(t), Brand.black);
  });

  testWidgets('Light and Dark override the phone, and System goes back', (
    t,
  ) async {
    await _open(t, phone: Brightness.light);
    await _pick(t, 'Dark');
    expect(_ground(t), Brand.black);
    expect(await _saved(), 'dark');

    await _pick(t, 'Light');
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _settle(t);
    expect(_ground(t), Brand.white);
    expect(await _saved(), 'light');

    await _pick(t, 'System');
    expect(_control(t).selected, ThemeMode.system);
    expect(_ground(t), Brand.black);

    final reopened = Appearance();
    await reopened.load();
    expect(reopened.value, ThemeMode.system);
  });

  for (final (saved, mode, phone, ground) in [
    ('light', ThemeMode.light, Brightness.dark, Brand.white),
    ('dark', ThemeMode.dark, Brightness.light, Brand.black),
  ]) {
    testWidgets('a saved $saved choice is kept', (t) async {
      await _open(t, phone: phone, saved: saved);
      expect(_control(t).selected, mode);
      expect(_ground(t), ground);
    });
  }
}
