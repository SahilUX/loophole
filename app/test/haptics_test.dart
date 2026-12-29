// Which haptic goes out for what, recorded on the platform channel. Nothing here says how any of them feels.
// The fake ring's streams never finish cancelling in widget tests, so none of those starts a measurement.
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/ring/ring_client.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:loophole/screens/breathe_screen.dart';
import 'package:loophole/screens/pair_screen.dart';
import 'package:loophole/screens/ring_screen.dart';
import 'package:loophole/screens/today_screen.dart';
import 'package:loophole/ui/appearance.dart';
import 'package:loophole/ui/brand.dart';
import 'package:loophole/ui/components.dart';
import 'package:loophole/ui/haptics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ring.dart';

const _selection = 'HapticFeedbackType.selectionClick';
const _toggle = 'HapticFeedbackType.lightImpact';
const _commit = 'HapticFeedbackType.mediumImpact';
const _success = 'HapticFeedbackType.successNotification';
const _warning = 'HapticFeedbackType.warningNotification';
const _error = 'HapticFeedbackType.errorNotification';

Future<void> _show(WidgetTester t, Widget screen) async {
  await t.pumpWidget(
    MaterialApp(theme: loopholeTheme(Brightness.light), home: screen),
  );
}

// The link chip pulses while there is no ring, so never wait for everything to stop.
Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await _wait(t);
  await t.tap(f);
  await _wait(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final played = <Object?>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUpAll(() async {
    final archivo = File('assets/fonts/Archivo.ttf').readAsBytes();
    await (FontLoader(
      'Archivo',
    )..addFont(archivo.then((b) => ByteData.sublistView(b)))).load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    played.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') played.add(call.arguments);
      return null;
    });
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );

  test('a phone that fails to play one breaks nothing', () async {
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => throw PlatformException(code: 'none'),
    );
    Haptics.commit();
    await settle();
  });

  group('controls', () {
    testWidgets('one selection per change of segment', (t) async {
      var selected = 1;
      await _show(
        t,
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Segmented<int>(
              values: const [1, 2],
              labels: const ['One', 'Two'],
              selected: selected,
              onChanged: (v) => setState(() => selected = v),
            ),
          ),
        ),
      );
      await _tap(t, find.text('One'));
      expect(played, isEmpty);
      await _tap(t, find.text('Two'));
      expect(played, [_selection]);
      await _tap(t, find.text('Two'));
      expect(played, [_selection]);
    });

    testWidgets('one toggle per switch, by the row or the switch', (t) async {
      var on = false;
      await _show(
        t,
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SwitchRow(
              title: 'Thing',
              value: on,
              onChanged: (v) => setState(() => on = v),
            ),
          ),
        ),
      );
      await _tap(t, find.text('Thing'));
      expect(played, [_toggle]);
      await _tap(t, find.byType(Switch));
      expect(played, [_toggle, _toggle]);
      expect(on, isFalse);
    });

    testWidgets('a selection per step of the date, none at the end', (t) async {
      await _show(
        t,
        Scaffold(
          body: DateStepper(
            label: 'Today',
            backLabel: 'Day before',
            nextLabel: 'Day after',
            onBack: () {},
          ),
        ),
      );
      await _tap(t, find.byTooltip('Day before'));
      expect(played, [_selection]);
      await _tap(t, find.byTooltip('Day after'));
      expect(played, [_selection]);
    });
  });

  group('sync', () {
    Future<void> today(WidgetTester t, FakeRing fake) async {
      final ring = RingController()
        ..client = fake
        ..link = LinkState.connected;
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
    }

    testWidgets('one success for a sync the person started', (t) async {
      await today(t, FakeRing());
      await _tap(t, find.byTooltip('Sync now'));
      expect(played, [_success]);
    });

    testWidgets('one error for one that fails, again on Try again', (t) async {
      await today(t, FakeRing()..silent.add('bounds'));
      await _tap(t, find.byTooltip('Sync now'));
      expect(played, [_error]);
      await _tap(t, find.text('Try again'));
      expect(played, [_error, _error]);
    });

    testWidgets('an error when the ring has records and sends none', (t) async {
      await today(t, FakeRing()..bounds = (1, 9));
      await _tap(t, find.byTooltip('Sync now'));
      expect(played, [_error]);
      expect(find.textContaining('Sync failed'), findsOneWidget);
    });

    testWidgets('an error when a stop is still not confirmed', (t) async {
      final fake = FakeRing()..silent.addAll(['live start', 'live stop']);
      final ring = RingController()
        ..client = fake
        ..link = LinkState.connected;
      await ring.startLiveHr();
      await t.pump();
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
      await _tap(t, find.byTooltip('Sync now'));
      expect(fake.count('live stop'), 2);
      expect(played, [_error]);
      expect(find.textContaining('didn\'t confirm'), findsOneWidget);
      fake.silent.clear();
      played.clear();
      await _tap(t, find.byTooltip('Sync now'));
      expect(played, [_success]);
    });

    test('nothing for the syncs the app starts', () async {
      final fake = FakeRing();
      final ring = fakeController({'a': fake});
      await ring.choose(ringA);
      await settle();
      await ring.sync(); // as the timer does
      fake.silent.add('bounds');
      await ring.sync();
      expect(fake.count('bounds'), 3);
      expect(played, isEmpty);
      await ring.forget();
    });
  });

  group('a command', () {
    for (final (how, commands) in [
      ('refused', (FakeRing f) => f.refused),
      ('not answered', (FakeRing f) => f.silent),
    ]) {
      testWidgets('mode change $how: one error', (t) async {
        final fake = FakeRing();
        commands(fake).add('mode');
        final ring = RingController()..client = fake;
        await _show(t, RingScreen(ring: ring, appearance: Appearance()));
        await _tap(t, find.text('Chill'));
        expect(played, [_selection, _error]);
      });

      testWidgets('live heart rate $how: one error', (t) async {
        final fake = FakeRing();
        commands(fake).add('live start');
        final ring = RingController()..client = fake;
        await _show(t, TodayScreen(ring: ring, openSleep: () {}));
        await _tap(t, find.text('Measure'));
        expect(played, [_commit, _error]);
      });

      testWidgets('breathing $how: one error', (t) async {
        final fake = FakeRing();
        commands(fake).add('breath start');
        final ring = RingController()..client = fake;
        await _show(t, BreatheScreen(ring: ring));
        await _tap(t, find.text('Start'));
        expect(played, [_commit, _error]);
      });
    }

    for (final (sensor, start, starting) in [
      (
        'live',
        (RingController r) => r.startLiveHr(),
        (RingController r) => r.liveStarting,
      ),
      (
        'breath',
        (RingController r) => r.startBreath(const Duration(minutes: 1)),
        (RingController r) => r.breathStarting,
      ),
    ]) {
      test('$sensor: a failed start is known before its stop ends', () async {
        final stop = Completer<void>();
        final fake = FakeRing()
          ..silent.add('$sensor start')
          ..held['$sensor stop'] = stop;
        final ring = RingController()..client = fake;
        expect(await start(ring), isFalse);
        expect(starting(ring), isTrue);
        expect(await start(ring), isNull);
        expect(fake.count('$sensor start'), 1);
        stop.complete();
        await settle();
        expect(starting(ring), isFalse);
        expect(fake.count('$sensor stop'), 1);
      });
    }

    for (final (button, sensor) in [('Measure', 'live'), ('Start', 'breath')]) {
      testWidgets('$button is off until a failed start is stopped', (t) async {
        final stop = Completer<void>();
        final fake = FakeRing()
          ..silent.add('$sensor start')
          ..held['$sensor stop'] = stop;
        final ring = RingController()..client = fake;
        await _show(
          t,
          button == 'Start'
              ? BreatheScreen(ring: ring)
              : TodayScreen(ring: ring, openSleep: () {}),
        );
        bool enabled() => t
            .getSemantics(find.bySemanticsLabel(button))
            .flagsCollection
            .isEnabled
            .toBoolOrNull()!;
        expect(enabled(), isTrue);
        await _tap(t, find.text(button));
        expect(enabled(), isFalse);
        stop.complete();
        await _wait(t);
        expect(enabled(), isTrue);
      });
    }

    testWidgets('Start is ignored while live heart rate is starting', (
      t,
    ) async {
      final answer = Completer<void>();
      final fake = FakeRing()
        ..refused.add('live start')
        ..held['live start'] = answer;
      final ring = RingController()..client = fake;
      final live = ring.startLiveHr();
      await _show(t, BreatheScreen(ring: ring));
      await _tap(t, find.text('Start'));
      expect(played, isEmpty);
      expect(fake.count('breath start'), 0);
      answer.complete();
      await t.pump();
      expect(await live, isFalse);
    });

    testWidgets('a mode change that works has no result', (t) async {
      final ring = RingController()..client = FakeRing();
      await _show(t, RingScreen(ring: ring, appearance: Appearance()));
      await _tap(t, find.text('Chill'));
      expect(played, [_selection]);
    });
  });

  group('pairing', () {
    for (final works in [true, false]) {
      testWidgets('commit, then ${works ? 'success' : 'error'}', (t) async {
        final ring = RingController(
          connectRing: (id, name) async =>
              works ? FakeRing() : throw StateError(secret),
          openStore: (name) async => MemoryStore(),
        );
        // Its own onCancel: without one, cancelling never finishes in a widget test.
        final found = StreamController<FoundRing>(onCancel: () async {});
        await _show(
          t,
          PairScreen(
            ring: ring,
            ensurePermissions: () async => true,
            scan: () => found.stream,
          ),
        );
        found.add(ringA);
        await _wait(t);
        await t.tap(find.text('Use this ring'));
        await _wait(t);
        expect(played, [_commit, works ? _success : _error]);
        await t.pumpWidget(const SizedBox());
        // Not awaited: clearing the widget needs real time, which a widget test doesn't have.
        unawaited(ring.forget());
        await t.pump(const Duration(seconds: 6)); // the wait before a retry
      });
    }

    test('only the first try to connect is reported', () async {
      var tries = 0;
      final heard = <bool>[];
      final ring = RingController(
        connectRing: (id, name) async {
          tries++;
          return FakeRing();
        },
        openStore: (name) async => MemoryStore(),
      );
      await ring.choose(ringA, onFirstConnect: heard.add);
      await settle();
      await ring.client!.disconnect();
      await Future<void>.delayed(const Duration(milliseconds: 5100));
      expect(tries, 2);
      expect(heard, [true]);
      await ring.forget();
    });

    test('nothing for a ring forgotten before it connects', () async {
      final slow = Completer<RingClient>();
      final heard = <bool>[];
      final ring = RingController(
        connectRing: (id, name) => slow.future,
        openStore: (name) async => MemoryStore(),
      );
      await ring.choose(ringA, onFirstConnect: heard.add);
      await ring.forget();
      slow.complete(FakeRing());
      await settle();
      expect(heard, isEmpty);
    });
  });

  testWidgets('a warning when forgetting is confirmed, not on Cancel', (
    t,
  ) async {
    final ring = RingController()..client = FakeRing();
    await _show(t, RingScreen(ring: ring, appearance: Appearance()));
    await _tap(t, find.text('Forget this ring'));
    await _tap(t, find.text('Cancel'));
    expect(played, isEmpty);
    await _tap(t, find.text('Forget this ring'));
    await _tap(t, find.text('Forget'));
    expect(played, [_warning]);
  });
}
