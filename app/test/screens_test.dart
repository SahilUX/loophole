// Renders every screen and drawer in light and dark, on a phone and a wide window, with demo readings.
// A layout overflow or a thrown error fails the test. It proves the screens build, not that they look right.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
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
  String scene = 'full',
  required Brightness b,
  Size size = const Size(393, 852),
  RingController? paired,
}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  t.platformDispatcher.platformBrightnessTestValue = b;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  final ring = paired ?? RingController();
  if (paired == null) seedDemo(ring, scene: scene, wholeDay: true);
  await t.pumpWidget(LoopholeApp(ring: ring, appearance: Appearance()));
  await t.pump(const Duration(milliseconds: 300));
}

// The link chip pulses while connecting, so never wait for everything to stop.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Taps the bar's back button: Material's arrow on Android, Loophole's own chevron and title on iOS.
Future<void> _back(WidgetTester t) async {
  final material = find.byTooltip('Back');
  await t.tap(
    material.evaluate().isNotEmpty
        ? material.last
        : find.bySemanticsLabel('Back').last,
  );
}

/// Opens a sheet or a page from [open], then closes it again: Done for a sheet, the bar's back button for a
/// page.
Future<void> _visit(WidgetTester t, Finder open) async {
  await t.ensureVisible(open.first);
  await _settle(t);
  await t.tap(open.first);
  await _settle(t);
  if (find.text('Done').evaluate().isNotEmpty) {
    await t.tap(find.text('Done'));
  } else {
    await _back(t);
  }
  await _settle(t);
}

void main() {
  setUpAll(() async {
    // Real glyph widths: the test font draws every character as a square as wide as it is tall.
    final archivo = File('assets/fonts/Archivo.ttf').readAsBytes();
    await (FontLoader(
      'Archivo',
    )..addFont(archivo.then((b) => ByteData.sublistView(b)))).load();
  });

  for (final b in Brightness.values) {
    for (final size in const [Size(393, 852), Size(320, 640), Size(951, 669)]) {
      testWidgets(
        'every tab, page and sheet builds: ${b.name}, $size',
        variant: TargetPlatformVariant(const {
          TargetPlatform.android,
          TargetPlatform.iOS,
        }),
        (t) async {
          await _pump(t, scene: 'full', b: b, size: size);
          expect(find.textContaining('Recovery'), findsWidgets);
          await _visit(t, find.bySemanticsLabel(RegExp('^HRV:')));
          await _visit(t, find.byTooltip('About the recovery score'));
          await _visit(t, find.text('Breathwork'));
          await _visit(
            t,
            find.bySemanticsLabel(RegExp('^Ring battery details')),
          );

          await t.tap(find.text('Sleep').last);
          await _settle(t);
          expect(find.text('Time asleep'), findsOneWidget);
          await _visit(t, find.text('Heart rate overnight'));
          await _visit(t, find.text('All nights'));
          await _visit(t, find.text('How sleep is estimated'));

          await t.tap(find.text('Trends').last);
          await _settle(t);
          await _visit(t, find.text('Overnight HRV'));
          await t.tap(find.text('30 d'));
          await _settle(t);

          await t.tap(find.text('Ring').last);
          await _settle(t);
          await _visit(t, find.text('Ring activity'));
          await _visit(t, find.text('About Loophole'));
          // About, then its licences, then one licence's text: three pages deep and back.
          await t.ensureVisible(find.text('About Loophole'));
          await _settle(t);
          await t.tap(find.text('About Loophole'));
          await _settle(t);
          await _visit(t, find.text('Open-source licences'));
          await _back(t);
          await _settle(t);
          await t.ensureVisible(find.text('Leave sample data'));
          await _settle(t);
        },
      );

      testWidgets(
        'forgetting a ring asks first: ${b.name}, $size',
        variant: TargetPlatformVariant(const {
          TargetPlatform.android,
          TargetPlatform.iOS,
        }),
        (t) async {
          final ring = RingController()
            ..ringId = 'a'
            ..ringName = 'first';
          await _pump(t, b: b, size: size, paired: ring);
          await t.tap(find.text('Ring').last);
          await _settle(t);
          expect(find.text('Leave sample data'), findsNothing);
          await t.ensureVisible(find.text('Forget this ring'));
          await _settle(t);
          await t.tap(find.text('Forget this ring'));
          await _settle(t);
          expect(find.text('Forget this ring?'), findsOneWidget);
          await t.tap(find.text('Cancel'));
          await _settle(t);
          expect(ring.ringId, 'a');
        },
      );
    }

    for (final scene in ['empty', 'learning', 'lost', 'pair']) {
      testWidgets(
        '$scene builds: ${b.name}',
        variant: TargetPlatformVariant(const {
          TargetPlatform.android,
          TargetPlatform.iOS,
        }),
        (t) async {
          await _pump(t, scene: scene, b: b);
          if (scene == 'pair') {
            await t.pump(const Duration(seconds: 2));
            // One title: the large title, which folds into the bar on scroll.
            expect(find.text('Find your ring'), findsWidgets);
            // The one CTA is pinned at the bottom of the screen.
            final cta = t.getRect(find.text('Use this ring'));
            expect(cta.center.dy, greaterThan(852 * 0.8));
            // The ring glyph keeps its size inside the list.
            final glyph = t.getSize(
              find.descendant(
                of: find.byType(RingGlyph),
                matching: find.byType(CustomPaint),
              ),
            );
            expect(glyph, const Size.square(56));
            return;
          }
          for (final tab in ['Sleep', 'Trends', 'Ring']) {
            await t.tap(find.text(tab).last);
            await _settle(t);
          }
        },
      );
    }
  }

  testWidgets('system back closes the open tab\'s page, not another tab\'s', (
    t,
  ) async {
    await _pump(t, scene: 'full', b: Brightness.light);
    // Open Day on Today, then go to Sleep, where nothing is open.
    await t.tap(find.text('Heart rate').first);
    await _settle(t);
    expect(find.byTooltip('Day before'), findsOneWidget);
    await t.tap(find.text('Sleep').last);
    await _settle(t);
    // Back on Sleep's first page leaves the app: the shell lets the pop through.
    final scope = t.widget<PopScope<Object?>>(
      find.byType(PopScope<Object?>).first,
    );
    expect(scope.canPop, isTrue);
    // Back on Today closes Day and stays in the app.
    await t.tap(find.text('Today').last);
    await _settle(t);
    expect(
      t.widget<PopScope<Object?>>(find.byType(PopScope<Object?>).first).canPop,
      isFalse,
    );
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.byTooltip('Day before'), findsNothing);
    expect(
      t.widget<PopScope<Object?>>(find.byType(PopScope<Object?>).first).canPop,
      isTrue,
    );
  });
}
