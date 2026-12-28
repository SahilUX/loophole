// What the Android home screen widget is told, recorded on the platform channels. How it looks there is not tested.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ring.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const widget = MethodChannel('home_widget');
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  late Directory dir;
  late File image;
  late RingController ring;
  String? shown;
  Completer<void>? saving;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('loophole_test');
    image = File('${dir.path}/widget.png');
    shown = null;
    saving = null;
    messenger.setMockMethodCallHandler(paths, (_) async => dir.path);
    messenger.setMockMethodCallHandler(widget, (call) async {
      if (call.method == 'getWidgetData') return shown;
      if (call.method == 'saveWidgetData') {
        await saving?.future;
        shown = (call.arguments as Map)['data'] as String?;
      }
      return true;
    });
    ring = fakeController({'a': FakeRing()});
    await ring.choose(ringA);
    await settle();
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(paths, null);
    messenger.setMockMethodCallHandler(widget, null);
    await dir.delete(recursive: true);
  });

  test('forgetting the ring clears the widget', () async {
    await ring.updateWidget(force: true);
    expect(shown, image.path);
    expect(image.existsSync(), isTrue);
    await ring.forget();
    await settle();
    expect(shown, isNull);
    expect(image.existsSync(), isFalse);
  });

  test('an update still being drawn writes nothing after forget', () async {
    final update = ring.updateWidget(force: true);
    await ring.forget();
    await update;
    await settle();
    expect(shown, isNull);
    expect(image.existsSync(), isFalse);
  });

  test('an update still being saved is cleared after forget', () async {
    saving = Completer();
    final update = ring.updateWidget(force: true);
    while (!image.existsSync()) {
      await settle();
    }
    await settle();
    var forgotten = false;
    final forget = ring.forget().then((_) => forgotten = true);
    await settle();
    expect(forgotten, isFalse); // not before the widget is clear
    saving!.complete();
    await forget;
    expect(shown, isNull);
    expect(image.existsSync(), isFalse);
    await update;
  });

  test(
    'a widget left over from a forgotten ring goes at the next start',
    () async {
      await ring.updateWidget(force: true);
      // As when the app is closed in the middle of forgetting: the pairing is gone, the widget is not.
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('ringId');
      await prefs.remove('ringName');
      await fakeController({}).load();
      await settle();
      expect(shown, isNull);
      expect(image.existsSync(), isFalse);
      await ring.forget();
    },
  );

  test('the widget of a saved ring stays at the next start', () async {
    await ring.updateWidget(force: true);
    final next = fakeController({'a': FakeRing()});
    await next.load();
    await settle();
    expect(shown, image.path);
    await next.forget();
    await ring.forget();
  });
}
