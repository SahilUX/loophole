// Generated readings, from a fixed seed: none of them comes from a real ring, and nothing is stored or sent.
// Two things use them:
// - "Try with sample data" on the pairing page of every build. It lasts until the person leaves it or the app
//   restarts.
// - Demo builds (--dart-define=LOOPHOLE_DEMO=true), for screenshots and design checks on a simulator, which
//   start with them and never use Bluetooth.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'analysis/battery.dart';
import 'ring/identity.dart';
import 'ring/protocol.dart';
import 'ring/ring_controller.dart';

/// A demo build. False in the shipped app, also while it shows sample data ([RingController.demo]).
const kDemo = bool.fromEnvironment('LOOPHOLE_DEMO');

/// Which state to show: `full` (three weeks of nights), `learning` (two nights), `empty` (a new ring),
/// `lost` (stored readings, no connection), `syncing` (a new ring's first sync), or the pairing screen: `pair` (two made-up rings found), `pair-none`
/// (nothing found) and `pair-denied` (Bluetooth permission refused).
const kDemoScene = String.fromEnvironment(
  'LOOPHOLE_SCENE',
  defaultValue: 'full',
);

/// The scene in use: [kDemoScene], unless the screenshot tour (demo_tour.dart) picked another at launch.
String demoScene = kDemoScene;

/// Made-up rings for the pairing screen in demo mode.
const demoRingNames = ['UH_0000DEMO4F2A', 'UH_0000DEMO91C7'];

/// Fill [ring] with generated readings for [scene] instead of loading or connecting.
/// [wholeDay]: see [demoRecords].
void seedDemo(RingController ring, {String? scene, bool wholeDay = kDemo}) {
  scene ??= demoScene;
  if (scene.startsWith('pair')) return;
  ring
    ..enterDemo()
    ..ringId = 'demo'
    ..ringName = 'demo'
    ..link = scene == 'lost' ? LinkState.connecting : LinkState.connected
    ..message = scene == 'lost'
        ? 'Can\'t reach your ring. Is it nearby, and not connected to another phone?'
        : null
    ..firmware = '0.0.0-demo'
    ..identity = RingIdentity(finishCode: 'XX', size: 10)
    ..mode = BatteryMode.chill
    ..spo2On = false;
  if (scene != 'lost') {
    ring.state = BatteryState(
      batteryPct: 72,
      microamps: -410,
      chargeState: 0,
      tempC: 31,
      millivolts: 3912,
      cellMah: 22,
    );
    final now = DateTime.now();
    for (var i = 0; i < 12; i++) {
      ring.battery.add(
        BatterySample(
          now.subtract(Duration(minutes: (11 - i) * 5)),
          73 - i ~/ 6,
          -410,
          false,
        ),
      );
    }
  }
  final nights = switch (scene) {
    'empty' || 'syncing' => 0,
    'learning' => 2,
    _ => 21,
  };
  ring.records.addAll(demoRecords(nights: nights, wholeDay: wholeDay));
  ring.syncing = scene == 'syncing'; // the first sync, still running
  ring.demoReady();
}

/// One record every 5 minutes: [nights] nights and days before now, plus today so far. [wholeDay] runs to
/// mid-afternoon at any hour, so the screenshots of a demo build show a full night and part of a day.
@visibleForTesting
List<Record> demoRecords({
  required int nights,
  DateTime? now,
  bool wholeDay = kDemo,
}) {
  final rnd = math.Random(7);
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final afternoon = DateTime(clock.year, clock.month, clock.day, 15, 30);
  final end = wholeDay && clock.isBefore(afternoon) ? afternoon : clock;
  final from = nights == 0
      ? today.add(const Duration(hours: 7))
      : today.subtract(Duration(days: nights)).add(const Duration(hours: 7));
  final out = <Record>[];
  var index = 1000;
  for (var t = from; t.isBefore(end); t = t.add(const Duration(minutes: 5))) {
    final dayNo = t.difference(today).inDays;
    final h = t.hour + t.minute / 60;
    // Asleep from about 23:15 to 06:50, a little different each night.
    final shift = math.sin(dayNo * 1.3) * 0.4;
    final asleep = h >= 23.25 + shift || h < 6.8 + shift;
    final restless = asleep && rnd.nextDouble() < 0.06;
    final off = !asleep && h > 19 && h < 19.6; // ring off for a shower
    final calm = 1 + math.sin(dayNo * 0.9) * 0.08; // nights vary a little
    final hr = off
        ? 0
        : asleep
        ? (54 + rnd.nextInt(6) - (h > 2 && h < 5 ? 3 : 0)) ~/ calm
        : 66 + rnd.nextInt(18);
    final hrv = off
        ? 0
        : asleep
        ? ((52 + rnd.nextInt(16)) * calm).round()
        : 34 + rnd.nextInt(14);
    final steps = asleep || off || h < 7.5 || h > 22.5
        ? 0
        : (rnd.nextDouble() < 0.5 ? rnd.nextInt(260) : rnd.nextInt(30));
    out.add(
      Record(
        index: index++,
        timestamp: t.millisecondsSinceEpoch ~/ 1000,
        hr: hr,
        rmssdMs: hrv,
        spo2: 101,
        pulseConfidence: 0,
        skinTempC: off
            ? 0.0
            : asleep
            ? 34.6 + rnd.nextDouble() * 0.4 + math.sin(dayNo * 0.7) * 0.2
            : 32.4 + rnd.nextDouble() * 0.8,
        secondTempC: null,
        motion: asleep
            ? (restless ? 9 + rnd.nextInt(10) : rnd.nextInt(4))
            : 12 + rnd.nextInt(30),
        steps: steps,
        byte28: 0,
        byte29: 0,
      ),
    );
  }
  return out;
}

/// Made-up ring activity log entries for the activity page in demo mode.
List<LogEntry> demoEvents() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return [
    for (var i = 0; i < 14; i++)
      LogEntry(const [84, 23, 83, 85, 81, 49, 84][i % 7], now - i * 2400, true),
  ];
}
