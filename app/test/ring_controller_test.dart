// Changing rings and failed reads, with a made-up ring in place of Bluetooth and stores kept in memory. Tests with
// that ring use plain test(): cancelling a stream never finishes in the fake time of testWidgets.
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

import 'frames.dart';

const _secret = 'invented error detail';

class _FakeRing extends Fake implements RingClient {
  _FakeRing({this.deviceId = 'a', this.version, this.sn});
  @override
  final String deviceId;
  final String? version, sn;

  /// Everything the app asked for, in order.
  final sent = <String>[];

  /// Commands that get no answer.
  final silent = <String>{};

  /// Commands the ring says no to.
  final refused = <String>{};

  /// Commands whose answer waits for the completer.
  final held = <String, Completer<void>>{};

  final breathing = StreamController<BreathSample>.broadcast();

  /// How far this ring's clock is from the phone's, in seconds.
  int clockOff = 0;

  (int?, int?) bounds = (null, null);
  Future<List<Record>> history = Future.value(const []);

  /// The indexes that records were asked for from.
  final starts = <int>[];
  Future<List<LogEntry>> Function() log = () async => const [];
  Completer<String?>? lateSerial;

  final _gone = Completer<void>();
  bool get closed => _gone.isCompleted;

  int count(String command) => sent.where((s) => s == command).length;

  Future<bool> _ask(String command) async {
    sent.add(command);
    final wait = held[command];
    if (wait != null) await wait.future;
    if (silent.contains(command)) throw TimeoutException(_secret);
    return !refused.contains(command);
  }

  /// The link drops by itself.
  void drop() => _gone.complete();

  @override
  Future<void> get disconnected => _gone.future;
  @override
  Future<void> disconnect() async {
    sent.add('disconnect');
    if (!closed) _gone.complete();
  }

  @override
  Stream<BatteryState> get states => const Stream.empty();
  @override
  Stream<LiveHr> get liveHr => const Stream.empty();
  @override
  Stream<BreathSample> get breath => breathing.stream;

  // No battery reading: one would make the controller draw the home screen widget.
  @override
  Future<BatteryState?> readState() async => null;
  @override
  Future<StatusFlags> diag() async =>
      StatusFlags(false, false, false, false, false);
  @override
  Future<String?> firmware() async => version;
  @override
  Future<String?> serial() => lateSerial?.future ?? Future.value(sn);

  @override
  Future<int> ringTime() async {
    await _ask('clock');
    return DateTime.now().millisecondsSinceEpoch ~/ 1000 + clockOff;
  }

  @override
  Future<(int?, int?)> historyBounds() async {
    await _ask('bounds');
    return bounds;
  }

  @override
  Future<List<Record>> records(int start) {
    starts.add(start);
    return history;
  }

  @override
  Future<List<LogEntry>> events() => log();

  @override
  Future<bool> setMode(BatteryMode mode) => _ask('mode');
  @override
  Future<bool> setSpo2(bool on) => _ask('spo2');
  @override
  Future<bool> startLiveHr() => _ask('live start');
  @override
  Future<bool> stopLiveHr() => _ask('live stop');
  @override
  Future<bool> startBreath() => _ask('breath start');
  @override
  Future<bool> stopBreath() => _ask('breath stop');
}

class _MemoryStore extends Fake implements RecordStore {
  final kept = <Record>[];
  bool full = false;
  @override
  Future<List<Record>> load() async => List.of(kept);
  @override
  Future<void> append(Iterable<Record> records) async {
    if (full) throw const FileSystemException(_secret);
    kept.addAll(records);
  }
}

Record _record(int index) => Record(
  index: index,
  timestamp: fakeTime + index * 300,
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

final _a = FoundRing('a', 'first', -50);
final _b = FoundRing('b', 'second', -60);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

/// A controller whose Bluetooth is [rings], by device id, and whose files are [stores], by ring name.
RingController _controller(
  Map<String, _FakeRing> rings, [
  Map<String, _MemoryStore>? stores,
]) {
  final files = stores ?? {};
  return RingController(
    connectRing: (id, name) async => rings[id]!,
    openStore: (name) async => files.putIfAbsent(name, _MemoryStore.new),
  );
}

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
      final store = _MemoryStore()..kept.add(_record(1));
      final fake = _FakeRing(version: '1.2.3', sn: 'zz-ZZ09-fake');
      final ring = _controller({'a': fake}, {'first': store});
      await ring.choose(_a);
      await _settle();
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
      final fake = _FakeRing();
      final ring = _controller({'a': fake});
      await ring.choose(_a);
      await _settle();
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
      final fake = _FakeRing();
      final ring = _controller({'a': fake});
      await ring.choose(_a);
      await _settle();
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
      await ring.forget();
      await t.pump(const Duration(seconds: 5));
      expect(ring.breathRunning, isFalse);
      expect(ring.breath, isNull);
      expect(ring.breathHr, isEmpty);
    });
  });

  group('changing rings', () {
    test('the second ring shows its own details', () async {
      final a = _FakeRing(version: '1.1.1', sn: 'zz-YY08-fake');
      final b = _FakeRing(deviceId: 'b', version: '2.2.2', sn: 'zz-ZZ12-fake');
      final ring = _controller({'a': a, 'b': b});
      await ring.choose(_a);
      await _settle();
      await ring.forget();
      await ring.choose(_b);
      await _settle();
      expect(ring.firmware, '2.2.2');
      expect(ring.identity?.finishCode, 'ZZ');
      expect(ring.identity?.size, 12);
      await ring.forget();
    });

    test('the old connection loop leaves the new ring alone', () async {
      final a = _FakeRing(), b = _FakeRing(deviceId: 'b');
      final asked = <String>[];
      final ring = RingController(
        connectRing: (id, name) async {
          asked.add(id);
          return id == 'a' ? a : b;
        },
        openStore: (name) async => _MemoryStore(),
      );
      await ring.choose(_a);
      await _settle();
      unawaited(ring.forget());
      await ring.choose(_b);
      await _settle();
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
      final a = _FakeRing(), b = _FakeRing(deviceId: 'b');
      final slow = Completer<RingClient>();
      final ring = RingController(
        connectRing: (id, name) => id == 'a' ? slow.future : Future.value(b),
        openStore: (name) async => _MemoryStore(),
      );
      await ring.choose(_a);
      await ring.forget();
      await ring.choose(_b);
      await _settle();
      slow.complete(a);
      await _settle();
      expect(a.sent, ['disconnect']);
      expect(ring.client, same(b));
      expect(ring.link, LinkState.connected);
      await ring.forget();
    });

    test('a connection that fails after forget says nothing', () async {
      final slow = Completer<RingClient>();
      final ring = RingController(
        connectRing: (id, name) => slow.future,
        openStore: (name) async => _MemoryStore(),
      );
      await ring.choose(_a);
      await ring.forget();
      slow.completeError(StateError(_secret));
      await _settle();
      expect(ring.link, LinkState.noRing);
      expect(ring.message, isNull);
    });

    test('a late sync stays out of the new ring\'s readings', () async {
      final reply = Completer<List<Record>>();
      final a = _FakeRing()
        ..bounds = (1, 2)
        ..history = reply.future;
      final stores = <String, _MemoryStore>{};
      final ring = _controller({'a': a, 'b': _FakeRing(deviceId: 'b')}, stores);
      await ring.choose(_a);
      await _settle();
      expect(ring.syncing, isTrue);
      await ring.forget();
      expect(ring.syncing, isFalse);
      await ring.choose(_b);
      await _settle();
      reply.complete([_record(1), _record(2)]);
      await _settle();
      expect(ring.records, isEmpty);
      expect(stores['first']!.kept, isEmpty);
      expect(stores['second']!.kept, isEmpty);
      await ring.forget();
    });

    test('a late serial number is not shown for the new ring', () async {
      final a = _FakeRing()..lateSerial = Completer<String?>();
      final ring = _controller({'a': a, 'b': _FakeRing(deviceId: 'b')});
      await ring.choose(_a);
      await _settle();
      await ring.forget();
      await ring.choose(_b);
      await _settle();
      a.lateSerial!.complete('zz-YY08-fake');
      await _settle();
      expect(ring.identity, isNull);
      await ring.forget();
    });
  });

  group('a command with no answer', () {
    late _FakeRing fake;
    late RingController ring;
    setUp(() async {
      fake = _FakeRing();
      ring = _controller({'a': fake});
      await ring.choose(_a);
      await _settle();
    });
    tearDown(() => ring.forget());

    void expectMessage() {
      expect(ring.message, contains('TimeoutException'));
      expect(ring.message, isNot(contains(_secret)));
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
        openStore: (name) async => _MemoryStore(),
      );

      for (final answer in ['refused', 'silent']) {
        test('$answer: says so, and the next sync sends it again', () async {
          final fake = _FakeRing();
          final deaf = answer == 'refused' ? fake.refused : fake.silent;
          final ring = _controller({'a': fake});
          await ring.choose(_a);
          await _settle();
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
        final first = _FakeRing(), second = _FakeRing();
        final ring = inTurn([Future.value(first), Future.value(second)]);
        await ring.choose(_a);
        await _settle();
        await start(ring);
        first.drop();
        await _settle();
        expect(ring.client, isNull);
        await ring.forget();
        await ring.choose(_a);
        await _settle();
        expect(second.sent.first, '$sensor stop');
        expect(second.count('$sensor stop'), 1);
        await ring.forget();
        expect(second.count('$sensor stop'), 1);
      });

      test('goes out on a connection that arrives after forget', () async {
        final first = _FakeRing(), second = _FakeRing();
        final slow = Completer<RingClient>();
        final ring = inTurn([Future.value(first), slow.future]);
        await ring.choose(_a);
        await _settle();
        await start(ring);
        first.silent.add('$sensor stop');
        await ring.forget();
        expect(first.closed, isTrue);
        expect(ring.message, isNull);
        await ring.choose(_a);
        await ring.forget();
        slow.complete(second);
        await _settle();
        expect(second.sent, ['$sensor stop', 'disconnect']);
        expect(ring.client, isNull);
      });

      test('is not sent to another ring', () async {
        final a = _FakeRing()..silent.add('$sensor stop');
        final b = _FakeRing(deviceId: 'b');
        final ring = _controller({'a': a, 'b': b});
        await ring.choose(_a);
        await _settle();
        await start(ring);
        await ring.forget();
        await ring.choose(_b);
        await _settle();
        expect(b.count('$sensor stop'), 0);
        await ring.forget();
      });

      test('is not owed after a refused start', () async {
        final fake = _FakeRing()..refused.add('$sensor start');
        final ring = _controller({'a': fake});
        await ring.choose(_a);
        await _settle();
        await start(ring);
        expect(ring.message, contains('refused'));
        await ring.forget();
        expect(fake.count('$sensor stop'), 0);
      });

      test('a start that works clears the old message', () async {
        final fake = _FakeRing()..silent.add('$sensor start');
        final ring = _controller({'a': fake});
        await ring.choose(_a);
        await _settle();
        await start(ring);
        expect(ring.message, isNotNull);
        fake.silent.clear();
        await start(ring);
        expect(running(ring), isTrue);
        expect(ring.message, isNull);
        await ring.forget();
      });

      test('a late refusal leaves a newer start\'s stop owed', () async {
        final answer = Completer<void>();
        final first = _FakeRing()
          ..held['$sensor start'] = answer
          ..refused.add('$sensor start');
        final second = _FakeRing();
        final ring = inTurn([Future.value(first), Future.value(second)]);
        await ring.choose(_a);
        await _settle();
        final late = start(ring);
        await ring.forget();
        await ring.choose(_a);
        await _settle();
        await start(ring);
        expect(running(ring), isTrue);
        answer.complete();
        await late;
        await ring.forget();
        expect(second.count('$sensor stop'), 1);
      });

      test('a late refusal does not bring back a confirmed stop', () async {
        final answer = Completer<void>();
        final fake = _FakeRing()..silent.add('$sensor stop');
        final next = _FakeRing()
          ..silent.add('$sensor stop')
          ..refused.add('$sensor start')
          ..held['$sensor start'] = answer;
        final last = _FakeRing();
        final ring = inTurn([
          Future.value(fake),
          Future.value(next),
          Future.value(last),
        ]);
        await ring.choose(_a);
        await _settle();
        await start(ring);
        await ring.forget(); // the stop stays owed
        await ring.choose(_a);
        await _settle();
        final late = start(ring);
        next.silent.clear();
        await ring.forget(); // confirmed here
        answer.complete();
        await late;
        await ring.choose(_a);
        await _settle();
        expect(last.count('$sensor stop'), 0);
        await ring.forget();
      });

      test(
        'a session ends with its link, and a new link sends its stop first',
        () async {
          final first = _FakeRing(), second = _FakeRing();
          final ring = inTurn([Future.value(first), Future.value(second)]);
          await ring.choose(_a);
          await _settle();
          await start(ring);
          first.drop();
          await _settle();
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
        final first = _FakeRing()..held['$sensor stop'] = reply;
        final ring = inTurn([Future.value(first), Future.value(_FakeRing())]);
        await ring.choose(_a);
        await _settle();
        await start(ring);
        final stopping = stop(ring);
        await _settle();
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
        final fake = _FakeRing();
        final ring = _controller({'a': fake});
        await ring.choose(_a);
        await _settle();
        await Future.wait([start(ring), start(ring)]);
        expect(fake.count('$sensor start'), 1);
        expect(running(ring), isTrue);
        fake.breathing.add(BreathSample(fakeTime, 60, 1, 1, 1, null));
        await _settle();
        expect(ring.breathHr, hasLength(sensor == 'breath' ? 1 : 0));
        await ring.forget();
      });
    });
  }

  test('live heart rate and breathing don\'t start at the same time', () async {
    const length = Duration(minutes: 1);
    final fake = _FakeRing();
    final ring = _controller({'a': fake});
    await ring.choose(_a);
    await _settle();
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
    final fake = _FakeRing()..silent.add('spo2');
    final ring = RingController()..client = fake;
    await ring.setSpo2(true);
    expect(ring.message, isNotNull);
    fake.silent.clear();
    await ring.setSpo2(true);
    expect(ring.spo2On, isTrue);
    expect(ring.message, isNull);
  });

  group('overlapping calls end with the last ring', () {
    late _FakeRing b;
    late Map<String, _MemoryStore> stores;
    late Completer<RecordStore> slowStore;
    late RingController ring;
    setUp(() {
      b = _FakeRing(deviceId: 'b');
      stores = {
        'first': _MemoryStore()..kept.add(_record(1)),
        'second': _MemoryStore()..kept.add(_record(2)),
      };
      slowStore = Completer();
      ring = RingController(
        connectRing: (id, name) async => id == 'b' ? b : _FakeRing(),
        openStore: (name) =>
            name == 'first' ? slowStore.future : Future.value(stores[name]!),
      );
    });

    Future<void> expectSecond() async {
      await _settle();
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
      await Future.wait([ring.choose(_a), ring.choose(_b)]);
      await expectSecond();
    });

    test('a choice while the first ring\'s store still opens', () async {
      final first = ring.choose(_a);
      await _settle();
      expect(ring.ringId, 'a');
      await ring.choose(_b);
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
      await _settle();
      await ring.choose(_b);
      slowStore.complete(stores['first']!);
      await loading;
      await expectSecond();
    });
  });

  group('events', () {
    test('loading, then newest first', () async {
      final reply = Completer<List<LogEntry>>();
      final ring = RingController()
        ..client = (_FakeRing()..log = () => reply.future);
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
      final fake = _FakeRing()..log = () async => throw StateError(_secret);
      final ring = RingController()
        ..client = fake
        ..events = [LogEntry(83, fakeTime, true)];
      await ring.loadEvents();
      expect(ring.eventsLoading, isFalse);
      expect(ring.eventsError, contains('StateError'));
      expect(ring.eventsError, isNot(contains(_secret)));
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
        ..client = _FakeRing()
        ..message = 'Sync failed.';
      await ring.sync();
      expect(ring.message, isNull);
    });

    test('records that could not be saved are asked for again', () async {
      final fake = _FakeRing()
        ..bounds = (1, 2)
        ..history = Future.value([_record(1), _record(2)]);
      final store = _MemoryStore()..full = true;
      final ring = _controller({'a': fake}, {'first': store});
      await ring.choose(_a);
      await _settle();
      expect(ring.records, isEmpty);
      expect(ring.message, startsWith('Sync failed'));
      expect(ring.message, isNot(contains(_secret)));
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
      final fake = _FakeRing()
        ..bounds = (10, 22)
        ..history = Future.value([old, a]); // cut short
      final store = _MemoryStore()..kept.add(old);
      final ring = _controller({'a': fake}, {'first': store});
      await ring.choose(_a);
      await _settle();
      fake.history = Future.value([a, b]);
      await ring.sync();
      expect(fake.starts, [20, 21]);
      expect(ring.records, [a, b, old]);
      expect(store.kept, [old, a, b]);
      await ring.forget();
    });

    test('a message that appears during the sync stays', () async {
      final reply = Completer<List<Record>>();
      final ring = RingController()
        ..client = (_FakeRing()
          ..bounds = (1, 1)
          ..history = reply.future);
      final done = ring.sync();
      ring.message = 'Something else.';
      reply.complete(const []);
      await done;
      expect(ring.message, 'Something else.');
    });
  });

  group('the ring\'s clock', () {
    test('is read on each sync, and forgotten with the ring', () async {
      final fake = _FakeRing()..clockOff = -600;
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
      final fake = _FakeRing()..clockOff = -600;
      final ring = RingController()..client = fake;
      await ring.sync();
      expect(ring.clockOffset, isNotNull);
      fake.silent.add('clock');
      await ring.sync();
      expect(ring.clockOffset, isNull);
    });

    test('a ring that doesn\'t say still syncs', () async {
      final fake = _FakeRing()..silent.add('clock');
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
        ..client = (_FakeRing()..log = () => reply.future);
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
      final fake = _FakeRing()..log = () async => throw StateError(_secret);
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
      final ring = RingController()..client = _FakeRing();
      await _show(t, RingScreen(ring: ring, appearance: Appearance()));
      expect(find.byType(ErrorBox), findsNothing);
      ring.message = 'The mode change failed.';
      await _show(t, RingScreen(ring: ring, appearance: Appearance()));
      expect(find.text('The mode change failed.'), findsOneWidget);
    });

    testWidgets('Breathwork', (t) async {
      final ring = RingController()
        ..client = _FakeRing()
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
      final fake = _FakeRing();
      final ring = RingController()
        ..client = fake
        ..link = LinkState.connected
        ..message = 'Sync failed.';
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
      await t.ensureVisible(find.text('Try again'));
      await t.tap(find.text('Try again'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
      expect(fake.count('bounds'), 1);
      expect(find.byType(ErrorBox), findsNothing);
    });

    testWidgets('no button while not connected', (t) async {
      final ring = RingController()..message = 'Can\'t reach it.';
      await _show(t, TodayScreen(ring: ring, openSleep: () {}));
      expect(find.byType(ErrorBox), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });
  });
}
