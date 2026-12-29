// A made-up ring in place of Bluetooth and a store kept in memory. Cancelling one of its streams never finishes in
// the fake time of testWidgets: use plain test() for anything that does, or pump carefully.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/data/record_store.dart';
import 'package:loophole/ring/protocol.dart';
import 'package:loophole/ring/ring_client.dart';
import 'package:loophole/ring/ring_controller.dart';

import 'frames.dart';

/// Stands for Bluetooth error text, which must never reach the screen.
const secret = 'invented error detail';

class FakeRing extends Fake implements RingClient {
  FakeRing({this.deviceId = 'a', this.version, this.sn});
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

  /// Replies by first index, for those that differ from [history].
  final historyFrom = <int, List<Record>>{};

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
    if (silent.contains(command)) throw TimeoutException(secret);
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
    final reply = historyFrom[start];
    return reply == null ? history : Future.value(reply);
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

class MemoryStore extends Fake implements RecordStore {
  final kept = <Record>[];
  bool full = false;
  @override
  Future<List<Record>> load() async => List.of(kept);
  @override
  Future<void> append(Iterable<Record> records) async {
    if (full) throw const FileSystemException(secret);
    kept.addAll(records);
  }
}

Record storedRecord(int index) => Record(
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

final ringA = FoundRing('a', 'first', -50);
final ringB = FoundRing('b', 'second', -60);

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

/// A controller whose Bluetooth is [rings], by device id, and whose files are [stores], by ring name.
RingController fakeController(
  Map<String, FakeRing> rings, [
  Map<String, MemoryStore>? stores,
]) {
  final files = stores ?? {};
  return RingController(
    connectRing: (id, name) async => rings[id]!,
    openStore: (name) async => files.putIfAbsent(name, MemoryStore.new),
  );
}
