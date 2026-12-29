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

  test('sample readings end now, except in a demo build', () {
    for (final hour in [0, 3, 9, 18]) {
      final now = DateTime(2030, 3, 10, hour, 2);
      DateTime last({required bool wholeDay}) =>
          DateTime.fromMillisecondsSinceEpoch(
            demoRecords(
                  nights: 21,
                  now: now,
                  wholeDay: wholeDay,
                ).last.timestamp *
                1000,
          );
      expect(last(wholeDay: false), DateTime(2030, 3, 10, hour));
      expect(
        last(wholeDay: true),
        hour < 15 ? DateTime(2030, 3, 10, 15, 25) : DateTime(2030, 3, 10, hour),
      );
    }
    final ring = RingController();
    seedDemo(ring, scene: 'full', wholeDay: false);
    expect(
      ring.records.last.timestamp,
      lessThanOrEqualTo(DateTime.now().millisecondsSinceEpoch ~/ 1000),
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
