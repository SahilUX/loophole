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
    return accept(type, value);
  }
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

  test('a type that was not allowed is sent once it is', () async {
    final health = _FakeHealth(
      (type, _) => type != HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
    );
    final records = [_record(0, hrv: 40), _record(1, hrv: 41)];
    Future<(int, int)> export() =>
        HealthExport('ring', health: health).export(records);
    expect(await export(), (2, 2));
    health
      ..offered.clear()
      ..accept = (_, _) => true;
    expect(await export(), (2, 0));
    expect(health.offered, [
      (HealthDataType.HEART_RATE_VARIABILITY_RMSSD, 40.0),
      (HealthDataType.HEART_RATE_VARIABILITY_RMSSD, 41.0),
    ]);
    expect(await export(), (0, 0));
  });

  test('a list without the latest readings sends nothing twice', () async {
    final health = _FakeHealth((_, _) => true);
    final export = HealthExport('ring', health: health);
    final all = [_record(0), _record(1), _record(2)];
    expect(await export.export(all), (3, 0));
    expect(await export.export(all.sublist(0, 2)), (0, 0));
    expect(await export.export(all), (0, 0));
    expect(health.offered, hasLength(3));
  });

  test('an older version\'s marker counts for every type', () async {
    SharedPreferences.setMockInitialValues({
      'healthExportedUntil_ring': _record(0).timestamp,
    });
    final health = _FakeHealth((_, _) => true);
    final export = HealthExport('ring', health: health);
    expect(await export.export([_record(0, hrv: 40), _record(1, hrv: 41)]), (
      2,
      0,
    ));
  });
}
