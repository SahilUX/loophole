import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/demo.dart';
import 'package:loophole/main.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:loophole/ui/appearance.dart';
import 'package:loophole/ui/brand.dart';
import 'package:loophole/ui/components.dart';
import 'package:loophole/ui/page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _narrow = Size(375, 812);
const _ipad11 = Size(834, 1210);
const _ios = TargetPlatformVariant({TargetPlatform.iOS});

void _size(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _app(WidgetTester t, Size size) async {
  SharedPreferences.setMockInitialValues({});
  _size(t, size);
  final ring = RingController();
  seedDemo(ring, scene: 'full');
  await t.pumpWidget(LoopholeApp(ring: ring, appearance: Appearance()));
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

  for (final size in [_narrow, _ipad11]) {
    testWidgets('no row on the Ring page is cut off: $size', variant: _ios, (
      t,
    ) async {
      await _app(t, size);
      await t.tap(find.text('Ring').last);
      await _settle(t);
      final texts = find.descendant(
        of: find.byType(ListRow),
        matching: find.byType(RichText),
      );
      expect(texts, findsWidgets);
      for (final e in texts.evaluate()) {
        final p = e.renderObject! as RenderParagraph;
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      }
    });
  }

  testWidgets('the three recovery figures line up', variant: _ios, (t) async {
    await _app(t, _narrow);
    final tops = [
      for (final label in ['Time asleep', 'HRV vs usual', 'Low HR vs usual'])
        t
            .getTopLeft(
              find.ancestor(of: find.text(label), matching: find.byType(Stat)),
            )
            .dy,
    ];
    expect(tops.toSet(), hasLength(1));
  });

  group('the iOS large title', () {
    /// How far a page scrolls when its content is [height] tall.
    Future<double> scrolls(
      WidgetTester t,
      double height, {
      double textScale = 1,
    }) async {
      t.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      _size(t, _ipad11);
      await t.pumpWidget(
        MaterialApp(
          theme: loopholeTheme(Brightness.light),
          home: BrandPage(
            title: 'Trends',
            children: [SizedBox(height: height)],
          ),
        ),
      );
      final position = t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await t.pump();
      return position.maxScrollExtent;
    }

    testWidgets('folds away fully on a page a little too tall', variant: _ios, (
      t,
    ) async {
      // The bar is 44 + 52 tall, and the page adds 8 above and 32 below its content.
      const fits = 1210.0 - 44 - 52 - 8 - 32;
      expect(await scrolls(t, fits), 0);
      expect(await scrolls(t, fits + 1), 52);
      expect(await scrolls(t, fits + 30), 52);
      expect(await scrolls(t, fits + 200), 200);
    });

    for (final scale in [0.8, 1.35, 2.0, 3.1]) {
      testWidgets('has just enough room at text size $scale', variant: _ios, (
        t,
      ) async {
        // Tall enough to need no extra room, to measure the bar itself.
        await scrolls(t, 3000, textScale: scale);
        final bar = t.renderObject<RenderSliver>(
          find.byWidgetPredicate((w) => w is SliverPersistentHeader),
        );
        final title = bar.geometry!.scrollExtent - 44;
        final fits = 1210.0 - 44 - title - 8 - 32;
        expect(
          await scrolls(t, fits + 1, textScale: scale),
          moreOrLessEquals(title, epsilon: 0.01),
        );
        expect(await scrolls(t, fits, textScale: scale), lessThan(0.01));
      });
    }
  });
}
