// The pairing page of a demo build. Skipped unless the tests are built as one; the command is in the README.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/demo.dart';
import 'package:loophole/main.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:loophole/ui/appearance.dart';
import 'package:loophole/ui/components.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    final archivo = File('assets/fonts/Archivo.ttf').readAsBytes();
    await (FontLoader(
      'Archivo',
    )..addFont(archivo.then((b) => ByteData.sublistView(b)))).load();
  });

  const ready = kDemo && kDemoScene == 'pair-denied';
  testWidgets(
    'Allow Bluetooth asks the system for nothing',
    skip: !ready,
    (t) async {
      SharedPreferences.setMockInitialValues({});
      const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final ring = RingController();
      seedDemo(ring);
      await t.pumpWidget(LoopholeApp(ring: ring, appearance: Appearance()));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.widgetWithText(PrimaryButton, 'Allow Bluetooth'));
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Find your ring'), findsWidgets);
      expect(find.text('Ring ending 4F2A'), findsOneWidget);
      expect(calls, isEmpty);
    },
  );
}
