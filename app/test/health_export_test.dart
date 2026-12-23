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
}
