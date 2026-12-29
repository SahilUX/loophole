// "Try with sample data" in a normal build: in from the pairing page, out from the Ring page, and nothing asked of
// the phone or the ring in between. The Android-only rows on Ring aren't built here (the tests run on a computer),
// so their controller calls are made directly.
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart'
    show BleStatus, ReactiveBlePlatform, ScanMode, ScanResult, Uuid;
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/data/record_store.dart';
import 'package:loophole/demo.dart';
import 'package:loophole/main.dart';
import 'package:loophole/ring/protocol.dart';
import 'package:loophole/ring/ring_client.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:loophole/screens/day_screen.dart';
import 'package:loophole/screens/pair_screen.dart';
import 'package:loophole/screens/sleep_screen.dart';
import 'package:loophole/ui/appearance.dart';
import 'package:loophole/ui/brand.dart';
import 'package:loophole/ui/components.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bluetooth on a computer the plugin has no code for. On a Mac the plugin replaces it with its own channels.
class _FakeBle extends ReactiveBlePlatform {
  _FakeBle(this.calls);
  final List<String> calls;

  @override
  Future<void> initialize() async => calls.add('ble initialize');
  @override
  Stream<BleStatus> get bleStatusStream => const Stream.empty();
  @override
  Stream<ScanResult> get scanStream => const Stream.empty();
  @override
  Stream<void> scanForDevices({
    required List<Uuid> withServices,
    required ScanMode scanMode,
    required bool requireLocationServicesEnabled,
  }) {
    calls.add('ble scanForDevices');
    return Stream<void>.value(null);
  }
}

class _EmptyStore extends Fake implements RecordStore {
  @override
  Future<List<Record>> load() async => [];
}

/// Answers every plugin call with null and lists it as "channel method". Flutter's own channels are left alone.
List<String> _recordCalls() {
  final calls = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.allMessagesHandler = (channel, handler, message) {
    if (channel.startsWith('flutter/')) {
      return handler == null
          ? messenger.delegate.send(channel, message)
          : handler(message);
    }
    const codec = StandardMethodCodec();
    calls.add('$channel ${codec.decodeMethodCall(message).method}');
    return Future.value(codec.encodeSuccessEnvelope(null));
  };
  addTearDown(() => messenger.allMessagesHandler = null);
  return calls;
}

// The page can hold a spinner, so never wait for everything to stop.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapSample(WidgetTester t) async {
  await t.tap(find.text('Try with sample data'));
  await _settle(t);
}

/// The pairing page on its own, swapped out once there is a ring, as main.dart does.
Future<void> _showPairing(
  WidgetTester t,
  RingController ring, {
  required Future<bool> Function() ensurePermissions,
  required Stream<FoundRing> Function() scan,
}) => t.pumpWidget(
  MaterialApp(
    theme: loopholeTheme(Brightness.light),
    home: ListenableBuilder(
      listenable: ring,
      builder: (context, _) => ring.ringId == null
          ? PairScreen(
              ring: ring,
              ensurePermissions: ensurePermissions,
              scan: scan,
            )
          : const Text('Open'),
    ),
  ),
);

Widget _app(Widget screen) =>
    MaterialApp(theme: loopholeTheme(Brightness.light), home: screen);

Map<String, Object?> _saved(SharedPreferences prefs) => {
  for (final k in prefs.getKeys()) k: prefs.get(k),
};

void _expectCleared(RingController ring) {
  expect(ring.demo, isFalse);
  expect(ring.sampleMode, isFalse);
  expect(ring.ringId, isNull);
  expect(ring.ringName, isNull);
  expect(ring.link, LinkState.noRing);
  expect(ring.client, isNull);
  expect(ring.connected, isFalse);
  expect(ring.state, isNull);
  expect(ring.mode, isNull);
  expect(ring.firmware, isNull);
  expect(ring.identity, isNull);
  expect(ring.spo2On, isNull);
  expect(ring.battery, isEmpty);
  expect(ring.events, isEmpty);
  expect(ring.eventsLoading, isFalse);
  expect(ring.eventsError, isNull);
  expect(ring.liveHr, isNull);
  expect(ring.liveRunning, isFalse);
  expect(ring.breath, isNull);
  expect(ring.breathHr, isEmpty);
  expect(ring.breathRunning, isFalse);
  expect(ring.syncing, isFalse);
  expect(ring.healthStatus, isNull);
  expect(ring.message, isNull);
  expect(ring.records, isEmpty);
}

void main() {
  setUpAll(() async {
    final archivo = File('assets/fonts/Archivo.ttf').readAsBytes();
    await (FontLoader(
      'Archivo',
    )..addFont(archivo.then((b) => ByteData.sublistView(b)))).load();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('in from pairing, through every tab, and out again', (t) async {
    t.view.physicalSize = const Size(393, 852) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'healthOn': true,
      'askedBackground': true,
      'appearance': 'light',
    });
    final prefs = await SharedPreferences.getInstance();
    final saved = _saved(prefs);
    final calls = _recordCalls();
    final realBle = ReactiveBlePlatform.instance;
    addTearDown(() => ReactiveBlePlatform.instance = realBle);
    ReactiveBlePlatform.instance = _FakeBle(calls);

    final ring = RingController();
    await ring.load();
    ring.backgroundAllowed = false;
    await t.pumpWidget(LoopholeApp(ring: ring, appearance: Appearance()));
    await _settle(t);
    expect(find.text('Find your ring'), findsWidgets);
    // The recording works: the pairing page's own scan is in it.
    expect(calls, contains(endsWith(' scanForDevices')));
    calls.clear();

    await _tapSample(t);
    final chip = find.widgetWithText(StatusChip, 'Sample data');
    expect(ring.sampleMode, isTrue);
    expect(ring.records, isNotEmpty);
    expect(find.textContaining('Last reading'), findsOneWidget);
    expect(chip, findsOneWidget);

    await t.tap(find.text('Sleep').last);
    await _settle(t);
    expect(find.text('Time asleep'), findsOneWidget);
    expect(chip, findsOneWidget);
    await t.tap(find.text('Trends').last);
    await _settle(t);
    expect(find.text('Overnight HRV'), findsWidgets);
    expect(chip, findsOneWidget);
    await t.tap(find.text('Ring').last);
    await _settle(t);
    expect(find.text('Battery mode'), findsOneWidget);
    expect(chip, findsOneWidget);
    expect(find.text('Forget this ring'), findsNothing);
    final export = t.widget<ListRow>(
      find.widgetWithText(ListRow, 'Export my data'),
    );
    expect(export.enabled, isFalse);
    expect(export.subtitle, 'Off with sample data');

    await ring.setHealth(false);
    await ring.setHealth(true);
    await ring.exportHealth();
    await ring.allowBackground();
    await ring.updateWidget(force: true);
    unawaited(ring.sync()); // its made-up delay needs the pumps below
    await ring.setSpo2(true);
    await ring.setMode(BatteryMode.turbo);
    await ring.startLiveHr();
    await ring.startBreath(const Duration(minutes: 1));
    await _settle(t);

    await t.ensureVisible(find.text('Leave sample data'));
    await _settle(t);
    // Stopping the pairing page's scan is the one Bluetooth call allowed after the tap.
    expect(
      calls.where((c) => c != 'flutter_reactive_ble_scan cancel'),
      isEmpty,
    );
    await t.tap(find.text('Leave sample data'));
    await _settle(t);

    expect(find.text('Find your ring'), findsWidgets);
    expect(chip, findsNothing);
    await t.pump(const Duration(seconds: 3));
    _expectCleared(ring);
    expect(ring.healthOn, isTrue);
    expect(ring.backgroundAllowed, isFalse);
    expect(_saved(prefs), saved);
  });

  group('the pairing page', () {
    testWidgets('offers it when Bluetooth was refused', (t) async {
      final ring = RingController();
      await _showPairing(
        t,
        ring,
        ensurePermissions: () async => false,
        scan: () => fail('scanned without permission'),
      );
      await _settle(t);
      expect(
        find.widgetWithText(PrimaryButton, 'Allow Bluetooth'),
        findsOneWidget,
      );
      await _tapSample(t);
      expect(ring.sampleMode, isTrue);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('stops its scan', (t) async {
      final ring = RingController();
      final found = StreamController<FoundRing>();
      await _showPairing(
        t,
        ring,
        ensurePermissions: () async => true,
        scan: () => found.stream,
      );
      await _settle(t);
      expect(found.hasListener, isTrue);
      await _tapSample(t);
      expect(found.hasListener, isFalse);
      found.add(FoundRing('a', 'first', -50));
      await t.pump(const Duration(seconds: 30));
      expect(ring.ringId, 'demo');
    });

    testWidgets('ignores a permission reply that comes later', (t) async {
      final ring = RingController();
      final reply = Completer<bool>();
      var scans = 0;
      await _showPairing(
        t,
        ring,
        ensurePermissions: () => reply.future,
        scan: () {
          scans++;
          return const Stream.empty();
        },
      );
      await _settle(t);
      await _tapSample(t);
      reply.complete(true);
      await _settle(t);
      expect(scans, 0);
      expect(ring.sampleMode, isTrue);
    });

    testWidgets('opens no settings after a late refusal', (t) async {
      final calls = _recordCalls();
      final ring = RingController();
      final replies = [Future.value(false)];
      final lateReply = Completer<bool>();
      await _showPairing(
        t,
        ring,
        ensurePermissions: () =>
            replies.isEmpty ? lateReply.future : replies.removeLast(),
        scan: () => fail('scanned without permission'),
      );
      await _settle(t);
      await t.tap(find.widgetWithText(PrimaryButton, 'Allow Bluetooth'));
      await _settle(t);
      await _tapSample(t);
      lateReply.complete(false);
      await _settle(t);
      expect(calls, isEmpty);
      expect(ring.sampleMode, isTrue);
    });
  });

  testWidgets('the pages behind the tabs say so too', (t) async {
    final ring = RingController();
    seedDemo(ring, scene: 'full');
    final chip = find.widgetWithText(StatusChip, 'Sample data');
    await t.pumpWidget(_app(DayScreen(ring: ring)));
    expect(chip, findsOneWidget);
    await t.pumpWidget(_app(SleepScreen(ring: ring)));
    await t.ensureVisible(find.text('All nights'));
    await t.tap(find.text('All nights'));
    await _settle(t);
    expect(find.text('All nights'), findsWidgets);
    expect(chip, findsOneWidget);
    ring.leaveDemo();
    await t.pumpWidget(_app(DayScreen(ring: ring)));
    expect(chip, findsNothing);
  });

  testWidgets('a sample sync that ends after leaving changes nothing', (
    t,
  ) async {
    final ring = RingController();
    seedDemo(ring, scene: 'full');
    unawaited(ring.sync());
    ring.leaveDemo();
    ring.syncing = true; // a real one, started since
    await t.pump(const Duration(seconds: 3));
    expect(ring.syncing, isTrue);
  });

  testWidgets('sample breathing does not start after leaving', (t) async {
    final ring = RingController();
    seedDemo(ring, scene: 'full');
    await ring.startLiveHr();
    final starting = ring.startBreath(const Duration(minutes: 1));
    ring.leaveDemo();
    await starting;
    await t.pump(const Duration(seconds: 3));
    _expectCleared(ring);
  });

  test('settings that load late do not take over from sample data', () async {
    SharedPreferences.setMockInitialValues({
      'ringId': 'a',
      'ringName': 'first',
      'healthOn': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final saved = _saved(prefs);
    final store = Completer<RecordStore>();
    var connects = 0;
    final ring = RingController(
      openStore: (_) => store.future,
      connectRing: (_, _) async {
        connects++;
        throw StateError('no ring in this test');
      },
    );
    final loading = ring.load();
    await Future<void>.delayed(Duration.zero);
    seedDemo(ring, scene: 'full');
    final n = ring.records.length;
    store.complete(_EmptyStore());
    await loading;
    expect(ring.ringId, 'demo');
    expect(ring.records, hasLength(n));
    expect(connects, 0);

    ring.leaveDemo();
    _expectCleared(ring);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(ring.ringId, 'a');
    expect(connects, 1);
    expect(ring.healthOn, isTrue);
    expect(_saved(prefs), saved);
    await ring.forget();
  });
}
