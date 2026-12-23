import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/analysis/daily.dart';
import 'package:loophole/demo.dart';
import 'package:loophole/ring/protocol.dart';
import 'package:loophole/ring/ring_controller.dart';

void main() {
  test('demo mode is off unless asked for at build time', () {
    expect(kDemo, isFalse);
  });

  test('demo readings make whole nights', () {
    final now = DateTime(2030, 3, 10, 16);
    final recs = demoRecords(nights: 21, now: now);
    final ns = nights(recs, days: 21, today: now);
    expect(ns.length, greaterThanOrEqualTo(20));
    for (final n in ns) {
      expect(n.sleep.duration.inHours, inInclusiveRange(6, 9));
    }
    expect(
      demoRecords(nights: 0, now: now).every(
        (r) =>
            r.timestamp >= DateTime(2030, 3, 10).millisecondsSinceEpoch ~/ 1000,
      ),
      isTrue,
    );
  });

  test('seeding the demo twice starts afresh', () {
    final ring = RingController();
    seedDemo(ring, scene: 'full');
    final n = ring.records.length, b = ring.battery.length;
    ring
      ..events = demoEvents()
      ..eventsLoading = true
      ..eventsError = 'old'
      ..liveHr = LiveHr(1, 60, 1, 1, 0, null)
      ..breath = BreathSample(1, 60, 1, 1, 1, null)
      ..message = 'old'
      ..healthStatus = 'old'
      ..syncing = true;
    ring.breathHr.add((1, 60));
    seedDemo(ring, scene: 'full');
    expect(ring.records.length, n);
    expect(ring.battery.length, b);
    expect(ring.events, isEmpty);
    expect(ring.eventsLoading, isFalse);
    expect(ring.eventsError, isNull);
    expect(ring.liveHr, isNull);
    expect(ring.breath, isNull);
    expect(ring.breathHr, isEmpty);
    expect(ring.message, isNull);
    expect(ring.healthStatus, isNull);
    expect(ring.syncing, isFalse);
  });

  testWidgets(
    'demo breathing stops demo live heart rate, and stopping leaves nothing running',
    (t) async {
      final ring = RingController();
      seedDemo(ring, scene: 'full');
      await ring.startLiveHr();
      expect(ring.liveRunning, isTrue);
      await ring.startBreath(const Duration(minutes: 1));
      expect(ring.liveRunning, isFalse);
      expect(ring.breathRunning, isTrue);
      await t.pump(const Duration(seconds: 3));
      await ring.stopBreath();
      final live = ring.liveHr, breath = ring.breath;
      await t.pump(const Duration(seconds: 5));
      expect(ring.liveHr, same(live));
      expect(ring.breath, same(breath));
    },
  );
}
