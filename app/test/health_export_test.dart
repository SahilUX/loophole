import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:loophole/data/health_export.dart';
import 'package:loophole/ring/protocol.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'frames.dart';

/// Answers each write with [accept], and keeps what was offered.
class _FakeHealth extends Fake implements Health {
  _FakeHealth(this.accept);
  bool Function(HealthDataType type, double value) accept;
  final offered = <(HealthDataType, double)>[];

  /// The sleep sessions as Health Connect keeps them: one per id, replaced only by a higher version.
  final _sleep =
      <String, ({DateTime start, DateTime end, double version, int writes})>{};
  List<({DateTime start, DateTime end, double version, int writes})>
  get nights => _sleep.values.toList();
  Set<HealthDataType> granted = healthTypes.toSet();

  @override
  Future<void> configure() async {}

  @override
  Future<bool> writeHealthData({
    required double value,
    HealthDataUnit? unit,
    required HealthDataType type,
    required DateTime startTime,
    String? clientRecordId,
    double? clientRecordVersion,
    DateTime? endTime,
    RecordingMethod recordingMethod = RecordingMethod.automatic,
  }) async {
    offered.add((type, value));
    await Future<void>.delayed(
      Duration.zero,
    ); // let another export in, if it can
    final ok = accept(type, value);
    if (ok && type == HealthDataType.SLEEP_SESSION) {
      final old = _sleep[clientRecordId!];
      final higher = old == null || clientRecordVersion! > old.version;
      _sleep[clientRecordId] = (
        start: higher ? startTime : old.start,
        end: higher ? endTime! : old.end,
        version: higher ? clientRecordVersion! : old.version,
        writes: (old?.writes ?? 0) + 1,
      );
    }
    return ok;
  }

  @override
  Future<bool?> hasPermissions(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async => types.every(granted.contains);
}

Record _record(int i, {int hrv = 0}) => Record(
  index: i,
  timestamp: fakeTime + i * 300,
  hr: 60 + i,
  rmssdMs: hrv,
  spo2: 0,
  pulseConfidence: 0,
  skinTempC: null,
  secondTempC: null,
  motion: 0,
  steps: 0,
  byte28: 0,
  byte29: 0,
);

Record _at(DateTime t, {bool asleep = false}) => Record(
  index: 0,
  timestamp: t.millisecondsSinceEpoch ~/ 1000,
  hr: asleep ? 52 : 75,
  rmssdMs: 0,
  spo2: 0,
  pulseConfidence: 0,
  skinTempC: null,
  secondTempC: null,
  motion: asleep ? 0 : 40,
  steps: 0,
  byte28: 0,
  byte29: 0,
);

/// A record every five minutes from 20:00 on 14 January 2030 up to [until], asleep from 23:00 to 07:00 each night.
List<Record> _wornUntil(DateTime until) => [
  for (
    var t = DateTime(2030, 1, 14, 20);
    !t.isAfter(until);
    t = t.add(const Duration(minutes: 5))
  )
    _at(t, asleep: t.hour >= 23 || t.hour < 7),
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a reading Health Connect refuses counts as skipped', () async {
    final health = _FakeHealth(
      (type, value) =>
          type != HealthDataType.HEART_RATE_VARIABILITY_RMSSD || value <= 200,
    );
    final export = HealthExport('ring', health: health);
    expect(await export.export([_record(0, hrv: 201), _record(1, hrv: 40)]), (
      3,
      1,
    ));
    // Some were written, so the export moves on and doesn't write them twice.
    health.offered.clear();
    expect(await export.export([_record(0, hrv: 201), _record(1, hrv: 40)]), (
      0,
      0,
    ));
    expect(health.offered, isEmpty);
  });

  test('a write that throws counts as skipped', () async {
    final health = _FakeHealth(
      (type, value) => value == 60 ? throw Exception('no') : true,
    );
    final export = HealthExport('ring', health: health);
    expect(await export.export([_record(0), _record(1)]), (1, 1));
  });

  test('an export that wrote nothing is tried again', () async {
    final health = _FakeHealth((_, _) => false);
    final export = HealthExport('ring', health: health);
    expect(await export.export([_record(0), _record(1)]), (0, 2));
    health.accept = (_, _) => true;
    expect(await export.export([_record(0), _record(1)]), (2, 0));
    expect(await export.export([_record(0), _record(1)]), (0, 0));
  });

  group('sleep', () {
    final wake = DateTime(
      2030,
      1,
      15,
      6,
      55,
    ); // the last record of the first night

    Future<void> export(_FakeHealth health, DateTime until) =>
        HealthExport('ring', health: health).export(_wornUntil(until));

    test('a sync soon after waking leaves the night for a later one', () async {
      final health = _FakeHealth((_, _) => true);
      await export(health, DateTime(2030, 1, 15, 7, 30));
      expect(health.nights, isEmpty);
      // Each export is a new object that knows only what is saved, as after a restart.
      await export(health, DateTime(2030, 1, 15, 9));
      expect(health.nights.single.start, DateTime(2030, 1, 14, 23));
      expect(health.nights.single.end, wake);
      await export(health, DateTime(2030, 1, 15, 9));
      await export(health, DateTime(2030, 1, 15, 21));
      expect(health.nights.single.writes, 1);
    });

    /// Exports every ten minutes, as the app does while connected, from midnight to noon.
    Future<_FakeHealth> morning(bool Function(double hour) asleep) async {
      final health = _FakeHealth((_, _) => true);
      final day = DateTime(2030, 1, 15);
      final all = [
        for (var m = -240; m <= 720; m += 5)
          _at(day.add(Duration(minutes: m)), asleep: asleep(m / 60)),
      ];
      for (var n = 48; n <= all.length; n += 2) {
        await HealthExport('ring', health: health).export(all.sublist(0, n));
      }
      return health;
    }

    test('waking for a while leaves one session, the longer part', () async {
      final health = await morning(
        (h) => h >= -1 && h < 2 || h >= 2.5 && h < 7,
      );
      expect(health.nights.single.start, DateTime(2030, 1, 15, 2, 30));
      expect(health.nights.single.end, wake);
    });

    test('a still evening is replaced by the night after it', () async {
      final health = await morning(
        (h) => h >= -4 && h < -2.25 || h >= -1 && h < 7,
      );
      expect(health.nights.single.start, DateTime(2030, 1, 14, 23));
      expect(health.nights.single.end, wake);
    });

    test(
      'the last day counts when the new records start later in the day',
      () async {
        final health = _FakeHealth((_, _) => true);
        await export(health, DateTime(2030, 1, 14, 22));
        await export(health, DateTime(2030, 1, 15, 8, 30));
        expect(health.nights.single.end, wake);
      },
    );

    test('several nights in one export are each written once', () async {
      final health = _FakeHealth((_, _) => true);
      await export(health, DateTime(2030, 1, 17, 12));
      await export(health, DateTime(2030, 1, 17, 13));
      expect(health.nights.map((s) => s.end.day), [15, 16, 17]);
      expect(health.nights.map((s) => s.writes), [1, 1, 1]);
    });

    test('a refused night is tried again, and none is passed over', () async {
      var refusals = 1;
      final health = _FakeHealth(
        (type, _) => type != HealthDataType.SLEEP_SESSION || refusals-- <= 0,
      );
      await export(health, DateTime(2030, 1, 16, 12));
      expect(health.nights, isEmpty);
      await export(health, DateTime(2030, 1, 16, 12));
      expect(health.nights.map((s) => s.end.day), [15, 16]);
    });

    test(
      'a night an older version held back is written, earlier ones are not',
      () async {
        final lastExport = DateTime(2030, 1, 16, 7, 30);
        SharedPreferences.setMockInitialValues({
          'healthExportedUntil_ring': lastExport.millisecondsSinceEpoch ~/ 1000,
        });
        final health = _FakeHealth((_, _) => true);
        await export(health, DateTime(2030, 1, 16, 12));
        expect(health.nights.single.end, DateTime(2030, 1, 16, 6, 55));
      },
    );
  });

  test('two exports at once write each reading once', () async {
    final health = _FakeHealth((_, _) => true);
    final records = [_record(0), _record(1)];
    final results = await Future.wait([
      HealthExport('ring', health: health).export(records),
      HealthExport('ring', health: health).export(records),
    ]);
    expect(results, [(2, 0), (0, 0)]);
    expect(health.offered, hasLength(2));
  });

  test('only allowed types are offered, and none twice', () async {
    final health = _FakeHealth((_, _) => true);
    Future<(int, int)?> export(DateTime until) =>
        HealthExport('ring', health: health).export(_wornUntil(until));
    health.granted = {};
    expect(await export(DateTime(2030, 1, 15, 12)), isNull);
    health.granted = {HealthDataType.SLEEP_SESSION};
    expect(await export(DateTime(2030, 1, 15, 12)), (1, 0));
    expect(await export(DateTime(2030, 1, 15, 13)), (0, 0));
    expect(health.offered, hasLength(1));
  });

  test('nights wait until sleep is allowed', () async {
    final health = _FakeHealth((_, _) => true)
      ..granted = {HealthDataType.HEART_RATE};
    final worn = _wornUntil(DateTime(2030, 1, 16, 12));
    expect(await HealthExport('ring', health: health).export(worn), (
      worn.length,
      0,
    ));
    health.granted = healthTypes.toSet();
    expect(await HealthExport('ring', health: health).export(worn), (2, 0));
    expect(health.nights, hasLength(2));
  });
}
