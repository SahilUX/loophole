// Changing rings and failed reads, with the made-up ring from fake_ring.dart.
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/analysis/battery.dart';
import 'package:loophole/data/record_store.dart';
import 'package:loophole/demo.dart';
import 'package:loophole/ring/protocol.dart';
import 'package:loophole/ring/ring_client.dart';
import 'package:loophole/ring/ring_controller.dart';
import 'package:loophole/screens/breathe_screen.dart';
import 'package:loophole/screens/ring_screen.dart';
import 'package:loophole/screens/today_screen.dart';
import 'package:loophole/ui/appearance.dart';
import 'package:loophole/ui/brand.dart';
import 'package:loophole/ui/components.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ring.dart';
import 'frames.dart';

Future<void> _show(WidgetTester t, Widget screen) async {
  await t.pumpWidget(
    MaterialApp(theme: loopholeTheme(Brightness.light), home: screen),
  );
}

void main() {
  setUpAll(() async {
    final archivo = File('assets/fonts/Archivo.ttf').readAsBytes();
    await (FontLoader(
      'Archivo',
    )..addFont(archivo.then((b) => ByteData.sublistView(b)))).load();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('forget', () {
    test('clears everything but the stored readings', () async {
      final store = MemoryStore()..kept.add(storedRecord(1));
      final fake = FakeRing(version: '1.2.3', sn: 'zz-ZZ09-fake');
      final ring = fakeController({'a': fake}, {'first': store});
      await ring.choose(ringA);
      await settle();
      expect(ring.firmware, '1.2.3');
      expect(ring.identity?.size, 9);
      expect(ring.records, hasLength(1));
      ring
        ..state = BatteryState(
          batteryPct: 50,
          microamps: -1,
          chargeState: 0,
          tempC: 30,
        )
        ..liveHr = LiveHr(fakeTime, 60, 1, 1, 0, null)
        ..breath = BreathSample(fakeTime, 60, 1, 1, 1, null)
        ..events = [LogEntry(83, fakeTime, true)]
        ..eventsLoading = true
        ..eventsError = 'old'
        ..healthStatus = 'old'
        ..message = 'old'
        ..syncing = true;
      ring.battery.add(BatterySample(DateTime(2001), 50, -1, false));
      ring.breathHr.add((fakeTime, 60));

      await ring.forget();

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
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ringId'), isNull);
      expect(prefs.getString('ringName'), isNull);
      expect(store.kept, hasLength(1));
    });

    test('stops live heart rate on the ring, then disconnects', () async {
      final fake = FakeRing();
      final ring = fakeController({'a': fake});
      await ring.choose(ringA);
      await settle();
      await ring.startLiveHr();
      expect(ring.liveRunning, isTrue);
      await ring.forget();
      expect(fake.sent.skipWhile((s) => s != 'live start'), [
        'live start',
        'live stop',
        'disconnect',
      ]);
    });

    test('stops breathing on the ring, then disconnects', () async {
      final fake = FakeRing();
      final ring = fakeController({'a': fake});
      await ring.choose(ringA);
      await settle();
      await ring.startBreath(const Duration(minutes: 1));
      expect(ring.breathRunning, isTrue);
      await ring.forget();
      expect(fake.sent.skipWhile((s) => s != 'breath start'), [
        'breath start',
        'breath stop',
        'disconnect',
      ]);
    });

    testWidgets('stops demo breathing: no more samples', (t) async {
      final ring = RingController();
      seedDemo(ring, scene: 'full');
      await ring.startBreath(const Duration(minutes: 1));
      await t.pump(const Duration(seconds: 3));
      expect(ring.breathHr, isNotEmpty);
      // Not awaited: clearing the widget needs real time, which a widget test doesn't have.
      unawaited(ring.forget());
      await t.pump(const Duration(seconds: 5));
      expect(ring.breathRunning, isFalse);
      expect(ring.breath, isNull);
      expect(ring.breathHr, isEmpty);
    });
  });

  group('changing rings', () {
    test('the second ring shows its own details', () async {
      final a = FakeRing(version: '1.1.1', sn: 'zz-YY08-fake');
      final b = FakeRing(deviceId: 'b', version: '2.2.2', sn: 'zz-ZZ12-fake');
      final ring = fakeController({'a': a, 'b': b});
      await ring.choose(ringA);
      await settle();
      await ring.forget();
      await ring.choose(ringB);
      await settle();
      expect(ring.firmware, '2.2.2');
      expect(ring.identity?.finishCode, 'ZZ');
      expect(ring.identity?.size, 12);
      await ring.forget();
    });

    test('the old connection loop leaves the new ring alone', () async {
      final a = FakeRing(), b = FakeRing(deviceId: 'b');
      final asked = <String>[];
      final ring = RingController(
        connectRing: (id, name) async {
          asked.add(id);
          return id == 'a' ? a : b;
        },
        openStore: (name) async => MemoryStore(),
      );
      await ring.choose(ringA);
      await settle();
      unawaited(ring.forget());
      await ring.choose(ringB);
      await settle();
      expect(a.closed, isTrue);
      expect(b.closed, isFalse);
      expect(ring.client, same(b));
      expect(ring.link, LinkState.connected);
      expect(asked, ['a', 'b']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ringId'), 'b');
      await ring.forget();
    });

    test('a connection that arrives after forget is closed', () async {
      final a = FakeRing(), b = FakeRing(deviceId: 'b');
      final slow = Completer<RingClient>();
      final ring = RingController(
        connectRing: (id, name) => id == 'a' ? slow.future : Future.value(b),
        openStore: (name) async => MemoryStore(),
      );
      await ring.choose(ringA);
      await ring.forget();
      await ring.choose(ringB);
      await settle();
      slow.complete(a);
      await settle();
      expect(a.sent, ['disconnect']);
      expect(ring.client, same(b));
      expect(ring.link, LinkState.connected);
      await ring.forget();
    });

    test('a connection that fails after forget says nothing', () async {
      final slow = Completer<RingClient>();
      final ring = RingController(
        connectRing: (id, name) => slow.future,
        openStore: (name) async => MemoryStore(),
      );
      await ring.choose(ringA);
      await ring.forget();
      slow.completeError(StateError(secret));
      await settle();
      expect(ring.link, LinkState.noRing);
      expect(ring.message, isNull);
    });

    test('a late sync stays out of the new ring\'s readings', () async {
      final reply = Completer<List<Record>>();
      final a = FakeRing()
        ..bounds = (1, 2)
        ..history = reply.future;
      final stores = <String, MemoryStore>{};
      final ring = fakeController({
        'a': a,
        'b': FakeRing(deviceId: 'b'),
      }, stores);
      await ring.choose(ringA);
      await settle();
      expect(ring.syncing, isTrue);
      await ring.forget();
      expect(ring.syncing, isFalse);
      await ring.choose(ringB);
      await settle();
      reply.complete([storedRecord(1), storedRecord(2)]);
      await settle();
      expect(ring.records, isEmpty);
      expect(stores['first']!.kept, isEmpty);
      expect(stores['second']!.kept, isEmpty);
      await ring.forget();
    });

    test('a late serial number is not shown for the new ring', () async {
      final a = FakeRing()..lateSerial = Completer<String?>();
      final ring = fakeController({'a': a, 'b': FakeRing(deviceId: 'b')});
      await ring.choose(ringA);
      await settle();
      await ring.forget();
      await ring.choose(ringB);
      await settle();
      a.lateSerial!.complete('zz-YY08-fake');
      await settle();
      expect(ring.identity, isNull);
      await ring.forget();
    });
  });

  group('a command with no answer', () {
    late FakeRing fake;
    late RingController ring;
    setUp(() async {
      fake = FakeRing();
      ring = fakeController({'a': fake});
      await ring.choose(ringA);
      await settle();
    });
    tearDown(() => ring.forget());

    void expectMessage() {
      expect(ring.message, contains('TimeoutException'));
      expect(ring.message, isNot(contains(secret)));
    }

    test('battery mode', () async {
      fake.silent.add('mode');
      await ring.setMode(BatteryMode.critical);
      expectMessage();
      expect(ring.mode, BatteryMode.turbo);
    });

    test('blood oxygen', () async {
      fake.silent.add('spo2');
      await ring.setSpo2(true);
      expectMessage();
      expect(ring.spo2On, isFalse);
    });

    test('live heart rate is stopped once', () async {
      fake.silent.add('live start');
      await ring.startLiveHr();
      expectMessage();
      expect(ring.liveRunning, isFalse);
      expect(fake.count('live stop'), 1);
    });

    test('breathing is stopped once', () async {
      fake.silent.add('breath start');
      await ring.startBreath(const Duration(minutes: 1));
      expectMessage();
      expect(ring.breathRunning, isFalse);
      expect(fake.count('breath stop'), 1);
      await settle();
      await ring.forget();
      expect(fake.count('breath stop'), 1);
    });

    test('a breathing stop that also fails is still owed', () async {
      fake.silent.addAll(['breath start', 'breath stop']);
      await ring.startBreath(const Duration(minutes: 1));
      expect(fake.count('breath stop'), 1);
      await ring.forget();
      expect(fake.count('breath stop'), 2);
      expect(fake.closed, isTrue);
    });
  });

  for (final sensor in ['live', 'breath']) {
    group('a $sensor stop', () {
      Future<void> start(RingController ring) => sensor == 'live'
          ? ring.startLiveHr()
          : ring.startBreath(const Duration(minutes: 1));
      Future<void> stop(RingController ring) =>
          sensor == 'live' ? ring.stopLiveHr() : ring.stopBreath();
      bool running(RingController ring) =>
          sensor == 'live' ? ring.liveRunning : ring.breathRunning;

      /// Connects to each of [links] in turn.
      RingController inTurn(List<Future<RingClient>> links) => RingController(
        connectRing: (id, name) => links.removeAt(0),
        openStore: (name) async => MemoryStore(),
      );

      for (final answer in ['refused', 'silent']) {
        test('$answer: says so, and the next sync sends it again', () async {
          final fake = FakeRing();
          final deaf = answer == 'refused' ? fake.refused : fake.silent;
          final ring = fakeController({'a': fake});
          await ring.choose(ringA);
          await settle();
          await start(ring);
          await ring.sync();
          expect(fake.count('$sensor stop'), 0);
          deaf.add('$sensor stop');
          await stop(ring);
          expect(running(ring), isFalse);
          expect(ring.message, contains('didn\'t confirm'));
          await ring.sync();
          expect(fake.count('$sensor stop'), 2);
          expect(ring.message, contains('didn\'t confirm'));
          deaf.clear();
          await ring.sync();
          expect(fake.count('$sensor stop'), 3);
          expect(ring.message, isNull);
          await ring.sync();
          await ring.forget();
          expect(fake.count('$sensor stop'), 3);
        });
      }

      test('missed by a dropped link goes to the same ring later', () async {
        final first = FakeRing(), second = FakeRing();
        final ring = inTurn([Future.value(first), Future.value(second)]);
        await ring.choose(ringA);
        await settle();
        await start(ring);
        first.drop();
        await settle();
        expect(ring.client, isNull);
        await ring.forget();
        await ring.choose(ringA);
        await settle();
        expect(second.sent.first, '$sensor stop');
        expect(second.count('$sensor stop'), 1);
        await ring.forget();
        expect(second.count('$sensor stop'), 1);
      });

      test('goes out on a connection that arrives after forget', () async {
        final first = FakeRing(), second = FakeRing();
        final slow = Completer<RingClient>();
        final ring = inTurn([Future.value(first), slow.future]);
        await ring.choose(ringA);
        await settle();
        await start(ring);
        first.silent.add('$sensor stop');
        await ring.forget();
        expect(first.closed, isTrue);
        expect(ring.message, isNull);
        await ring.choose(ringA);
        await ring.forget();
        slow.complete(second);
        await settle();
        expect(second.sent, ['$sensor stop', 'disconnect']);
        expect(ring.client, isNull);
      });

      test('is not sent to another ring', () async {
        final a = FakeRing()..silent.add('$sensor stop');
        final b = FakeRing(deviceId: 'b');
        final ring = fakeController({'a': a, 'b': b});
        await ring.choose(ringA);
        await settle();
        await start(ring);
        await ring.forget();
        await ring.choose(ringB);
        await settle();
        expect(b.count('$sensor stop'), 0);
        await ring.forget();
      });

      test('is not owed after a refused start', () async {
        final fake = FakeRing()..refused.add('$sensor start');
        final ring = fakeController({'a': fake});
        await ring.choose(ringA);
        await settle();
        await start(ring);
        expect(ring.message, contains('refused'));
        await ring.forget();
        expect(fake.count('$sensor stop'), 0);
      });

      test('a start that works clears the old message', () async {
        final fake = FakeRing()..silent.add('$sensor start');
        final ring = fakeController({'a': fake});
        await ring.choose(ringA);
        await settle();
        await start(ring);
        expect(ring.message, isNotNull);
        await settle();
        fake.silent.clear();
        await start(ring);
        expect(running(ring), isTrue);
        expect(ring.message, isNull);
        await ring.forget();
      });

      test('a late refusal leaves a newer start\'s stop owed', () async {
        final answer = Completer<void>();
        final first = FakeRing()
          ..held['$sensor start'] = answer
          ..refused.add('$sensor start');
        final second = FakeRing();
        final ring = inTurn([Future.value(first), Future.value(second)]);
        await ring.choose(ringA);
        await settle();
        final late = start(ring);
        await ring.forget();
        await ring.choose(ringA);
        await settle();
        await start(ring);
        expect(running(ring), isTrue);
        answer.complete();
        await late;
        await ring.forget();
        expect(second.count('$sensor stop'), 1);
      });

      test('a late refusal does not bring back a confirmed stop', () async {
        final answer = Completer<void>();
        final fake = FakeRing()..silent.add('$sensor stop');
        final next = FakeRing()
          ..silent.add('$sensor stop')
          ..refused.add('$sensor start')
          ..held['$sensor start'] = answer;
        final last = FakeRing();
        final ring = inTurn([
          Future.value(fake),
          Future.value(next),
          Future.value(last),
        ]);
        await ring.choose(ringA);
        await settle();
        await start(ring);
        await ring.forget(); // the stop stays owed
        await ring.choose(ringA);
        await settle();
        final late = start(ring);
        next.silent.clear();
        await ring.forget(); // confirmed here
        answer.complete();
        await late;
        await ring.choose(ringA);
        await settle();
        expect(last.count('$sensor stop'), 0);
        await ring.forget();
      });

      test('an old ring\'s stop does not end a start on the next', () async {
        final oldStop = Completer<void>(), answer = Completer<void>();
        final a = FakeRing()
          ..silent.add('$sensor start')
          ..held['$sensor stop'] = oldStop;
        final b = FakeRing(deviceId: 'b')..held['$sensor start'] = answer;
        final ring = fakeController({'a': a, 'b': b});
        await ring.choose(ringA);
        await settle();
        await start(ring);
        final forgotten = ring.forget();
        await ring.choose(ringB);
        await settle();
        final next = start(ring);
        a.silent.add('$sensor stop');
        oldStop.complete();
        await forgotten;
        await settle();
        expect(ring.canStartSensor, isFalse);
        expect(ring.message, isNull);
        answer.complete();
        await next;
        expect(running(ring), isTrue);
        await ring.forget();
      });

      test(
        'a session ends with its link, and a new link sends its stop first',
        () async {
          final first = FakeRing(), second = FakeRing();
          final ring = inTurn([Future.value(first), Future.value(second)]);
          await ring.choose(ringA);
          await settle();
          await start(ring);
          first.drop();
          await settle();
          expect(running(ring), isFalse);
          await Future<void>.delayed(const Duration(milliseconds: 5100));
          expect(ring.client, second);
          expect(second.sent.first, '$sensor stop');
          expect(second.count('$sensor stop'), 1);
          await start(ring);
          expect(running(ring), isTrue);
          await ring.forget();
        },
      );

      test('an old link\'s stop does not end a session on the next', () async {
        final reply = Completer<void>();
        final first = FakeRing()..held['$sensor stop'] = reply;
        final ring = inTurn([Future.value(first), Future.value(FakeRing())]);
        await ring.choose(ringA);
        await settle();
        await start(ring);
        final stopping = stop(ring);
        await settle();
        first.drop();
        await Future<void>.delayed(const Duration(milliseconds: 5100));
        await start(ring);
        expect(running(ring), isTrue);
        reply.complete();
        await stopping;
        expect(running(ring), isTrue);
        await ring.forget();
      });

      test('two starts at once send one', () async {
        final fake = FakeRing();
        final ring = fakeController({'a': fake});
        await ring.choose(ringA);
        await settle();
        await Future.wait([start(ring), start(ring)]);
        expect(fake.count('$sensor start'), 1);
        expect(running(ring), isTrue);
        fake.breathing.add(BreathSample(fakeTime, 60, 1, 1, 1, null));
        await settle();
        expect(ring.breathHr, hasLength(sensor == 'breath' ? 1 : 0));
        await ring.forget();
      });
    });
  }

  test('live heart rate and breathing don\'t start at the same time', () async {
    const length = Duration(minutes: 1);
    final fake = FakeRing();
    final ring = fakeController({'a': fake});
    await ring.choose(ringA);
    await settle();
    await Future.wait([ring.startLiveHr(), ring.startBreath(length)]);
    expect(fake.count('live start'), 1);
    expect(fake.count('breath start'), 0);
    await ring.stopLiveHr();
    await Future.wait([ring.startBreath(length), ring.startLiveHr()]);
    expect(fake.count('live start'), 1);
    expect(fake.count('breath start'), 1);
    await ring.forget();
  });

  test('an SpO2 change that works clears the message', () async {
    final fake = FakeRing()..silent.add('spo2');
    final ring = RingController()..client = fake;
    await ring.setSpo2(true);
    expect(ring.message, isNotNull);
    fake.silent.clear();
    await ring.setSpo2(true);
    expect(ring.spo2On, isTrue);
    expect(ring.message, isNull);
  });

  group('overlapping calls end with the last ring', () {
    late FakeRing b;
    late Map<String, MemoryStore> stores;
    late Completer<RecordStore> slowStore;
    late RingController ring;
    setUp(() {
      b = FakeRing(deviceId: 'b');
      stores = {
        'first': MemoryStore()..kept.add(storedRecord(1)),
        'second': MemoryStore()..kept.add(storedRecord(2)),
      };
      slowStore = Completer();
      ring = RingController(
        connectRing: (id, name) async => id == 'b' ? b : FakeRing(),
        openStore: (name) =>
            name == 'first' ? slowStore.future : Future.value(stores[name]!),
      );
    });

    Future<void> expectSecond() async {
      await settle();
      expect(ring.ringId, 'b');
      expect(ring.ringName, 'second');
      expect(ring.client, same(b));
      expect(ring.records.single.index, 2);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ringId'), 'b');
      expect(prefs.getString('ringName'), 'second');
      await ring.forget();
    }

    test('two choices at once', () async {
      slowStore.complete(stores['first']!);
      await Future.wait([ring.choose(ringA), ring.choose(ringB)]);
      await expectSecond();
    });

    test('a choice while the first ring\'s store still opens', () async {
      final first = ring.choose(ringA);
      await settle();
      expect(ring.ringId, 'a');
      await ring.choose(ringB);
      slowStore.complete(stores['first']!);
      await first;
      await expectSecond();
    });

    test('a choice while the saved ring still loads', () async {
      SharedPreferences.setMockInitialValues({
        'ringId': 'a',
        'ringName': 'first',
      });
      final loading = ring.load();
      await settle();
      await ring.choose(ringB);
      slowStore.complete(stores['first']!);
      await loading;
      await expectSecond();
    });
  });

  group('events', () {
    test('loading, then newest first', () async {
      final reply = Completer<List<LogEntry>>();
      final ring = RingController()
        ..client = (FakeRing()..log = () => reply.future);
      final done = ring.loadEvents();
      expect(ring.eventsLoading, isTrue);
      reply.complete([
        LogEntry(83, fakeTime, true),
        LogEntry(84, fakeTime + 60, true),
      ]);
      await done;
      expect(ring.eventsLoading, isFalse);
      expect(ring.eventsError, isNull);
      expect(ring.events.map((e) => e.code), [84, 83]);
    });

    test('a failed read gives an error and keeps the old list', () async {
      final fake = FakeRing()..log = () async => throw StateError(secret);
      final ring = RingController()
        ..client = fake
        ..events = [LogEntry(83, fakeTime, true)];
      await ring.loadEvents();
      expect(ring.eventsLoading, isFalse);
      expect(ring.eventsError, contains('StateError'));
      expect(ring.eventsError, isNot(contains(secret)));
      expect(ring.events, hasLength(1));
      fake.log = () async => const [];
      await ring.loadEvents();
      expect(ring.eventsError, isNull);
      expect(ring.events, isEmpty);
    });

    test('not connected', () async {
      final ring = RingController();
      await ring.loadEvents();
      expect(ring.eventsLoading, isFalse);
      expect(ring.eventsError, 'Connect your ring to read its activity.');
    });
  });

  group('sync messages', () {
    test('a sync that works clears the old message', () async {
      final ring = RingController()
        ..client = FakeRing()
        ..message = 'Sync failed.';
      await ring.sync();
      expect(ring.message, isNull);
    });

    test('records that could not be saved are asked for again', () async {
      final fake = FakeRing()
        ..bounds = (1, 2)
        ..history = Future.value([storedRecord(1), storedRecord(2)]);
      final store = MemoryStore()..full = true;
      final ring = fakeController({'a': fake}, {'first': store});
      await ring.choose(ringA);
      await settle();
      expect(ring.records, isEmpty);
      expect(ring.message, startsWith('Sync failed'));
      expect(ring.message, isNot(contains(secret)));
      store.full = false;
      await ring.sync();
      expect(ring.records, hasLength(2));
      expect(store.kept, hasLength(2));
      await ring.forget();
    });

    test('after the ring\'s clock moved back, the next sync goes on', () async {
      Record at(int index, int time) => Record(
        index: index,
        timestamp: fakeTime + time,
        hr: 61,
        rmssdMs: 42,
        spo2: 97,
        pulseConfidence: 3,
        skinTempC: 30.5,
        secondTempC: null,
        motion: 5,
        steps: 12,
        byte28: 0,
        byte29: 0,
      );
      final old = at(20, 9000), a = at(21, 300), b = at(22, 600);
      final fake = FakeRing()
        ..bounds = (10, 22)
        ..history = Future.value([old, a]); // cut short
      final store = MemoryStore()..kept.add(old);
      final ring = fakeController({'a': fake}, {'first': store});
      await ring.choose(ringA);
      await settle();
      fake.history = Future.value([a, b]);
      await ring.sync();
      expect(fake.starts, [20, 21]);
      expect(ring.records, [a, b, old]);
      expect(store.kept, [old, a, b]);
      await ring.forget();
    });

    test(
      'a wrapped range whose second part is missing is a failed sync',
      () async {
        final a = storedRecord(65534), b = storedRecord(65535);
        final c = storedRecord(0), d = storedRecord(1);
        final store = MemoryStore();
        final fake = FakeRing()
          ..bounds = (65534, 1)
          ..historyFrom[65534] = [a, b]
          ..historyFrom[65535] = [b];
        final ring = fakeController({'a': fake}, {'first': store});
        await ring.choose(ringA);
        await settle();
        expect(store.kept, [a, b]);
        expect(await ring.sync(), isFalse);
        expect(ring.message, startsWith('Sync failed'));
        expect(ring.records, unorderedEquals([a, b]));
        fake.historyFrom[0] = [c, d];
        expect(await ring.sync(), isTrue);
        expect(fake.starts, [65534, 0, 65535, 0, 65535, 0]);
        expect(ring.records, unorderedEquals([a, b, c, d]));
        expect(store.kept, [a, b, c, d]);
        await ring.forget();
      },
    );

    test('a message that appears during the sync stays', () async {
      final reply = Completer<List<Record>>();
      final ring = RingController()
        ..client = (FakeRing()
          ..bounds = (1, 1)
          ..history = reply.future);
      final done = ring.sync();
      ring.message = 'Something else.';
      reply.complete([storedRecord(1)]);
      await done;
      expect(ring.message, 'Something else.');
    });
  });

  group('the ring\'s clock', () {
    test('is read on each sync, and forgotten with the ring', () async {
      final fake = FakeRing()..clockOff = -600;
      final ring = RingController()..client = fake;
      await ring.sync();
      expect(ring.clockOffset, closeTo(-600, 5));
      fake.clockOff = 0;
      await ring.sync();
      expect(ring.clockOffset, closeTo(0, 5));
      await ring.forget();
      expect(ring.clockOffset, isNull);
    });

    test('an old difference goes when the ring stops saying', () async {
      final fake = FakeRing()..clockOff = -600;
      final ring = RingController()..client = fake;
      await ring.sync();
      expect(ring.clockOffset, isNotNull);
      fake.silent.add('clock');
      await ring.sync();
      expect(ring.clockOffset, isNull);
    });

    test('a ring that doesn\'t say still syncs', () async {
      final fake = FakeRing()..silent.add('clock');
      final ring = RingController()..client = fake;
      await ring.sync();
      expect(fake.count('bounds'), 1);
      expect(ring.clockOffset, isNull);
      expect(ring.message, isNull);
    });
  });

  group('activity page', () {
    testWidgets('loading, then empty', (t) async {
      final reply = Completer<List<LogEntry>>();
      final ring = RingController()
        ..client = (FakeRing()..log = () => reply.future);
      await _show(t, ActivityScreen(ring: ring));
      expect(find.byType(LoadingRows), findsOneWidget);
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(LoadingRows), findsOneWidget);
      expect(find.byType(EmptyState), findsNothing);
      reply.complete(const []);
      await t.pump();
      await t.pump();
      expect(find.byType(LoadingRows), findsNothing);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.byType(ErrorBox), findsNothing);
    });

    testWidgets('an error can be tried again', (t) async {
      final fake = FakeRing()..log = () async => throw StateError(secret);
      final ring = RingController()..client = fake;
      await _show(t, ActivityScreen(ring: ring));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(LoadingRows), findsNothing);
      expect(find.byType(EmptyState), findsNothing);
      expect(find.byType(ErrorBox), findsOneWidget);
      fake.log = () async => [LogEntry(83, fakeTime, true)];
      await t.tap(find.text('Try again'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
      expect(find.byType(ErrorBox), findsNothing);
      expect(find.text('Charging'), findsOneWidget);
    });
  });

  group('a failed command says so where it was tapped', () {
    testWidgets('Ring', (t) async {
      final ring = RingController()..client = FakeRing();
      await _show(t, RingScreen(ring: ring, appearance: Appearance()));
      expect(find.byType(ErrorBox), findsNothing);
      ring.message = 'The mode change failed.';
      await _show(t, RingScreen(ring: ring, appearance: Appearance()));
      expect(find.text('The mode change failed.'), findsOneWidget);
    });

    testWidgets('Breathwork', (t) async {
      final ring = RingController()
        ..client = FakeRing()
        ..message = 'Breathing mode didn\'t start.';
      await _show(t, BreatheScreen(ring: ring));
      expect(find.text('Breathing mode didn\'t start.'), findsOneWidget);
    });
  });

  group('Today', () {
    testWidgets('a note when the ring\'s clock is off', (t) async {
      final ring = RingController()..clockOffset = -600;
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
      expect(find.textContaining('about 10 minutes behind'), findsOneWidget);
      expect(find.byType(ErrorBox), findsNothing);
      ring.clockOffset = 5;
      ring.demoReady();
      await t.pump();
      expect(find.textContaining('minutes behind'), findsNothing);
    });

    testWidgets('Try again syncs and clears the message', (t) async {
      final fake = FakeRing()..silent.add('bounds');
      final ring = RingController()
        ..client = fake
        ..link = LinkState.connected;
      await ring.sync();
      expect(ring.message, startsWith('Sync failed'));
      fake.silent.clear();
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
      await t.ensureVisible(find.text('Try again'));
      await t.tap(find.text('Try again'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
      expect(fake.count('bounds'), 2);
      expect(find.byType(ErrorBox), findsNothing);
    });

    testWidgets('no Try again for what a sync does not retry', (t) async {
      final fake = FakeRing()
        ..silent.add('bounds')
        ..refused.add('mode');
      final ring = RingController()
        ..client = fake
        ..link = LinkState.connected;
      await ring.sync();
      await ring.setMode(BatteryMode.chill);
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
      expect(find.text('The ring refused that mode change.'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('no button while not connected', (t) async {
      final ring = RingController()..message = 'Can\'t reach it.';
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
      expect(find.byType(ErrorBox), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });
  });
}
