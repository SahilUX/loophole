// Writes ring readings to Health Connect, so other apps can use them. Untested. Not offered on iOS: Apple Health
// stays off until it has been tried on a device.
// Write-only: Loophole never reads other apps' health data. No breathing rate: the byte that might hold it isn't
// understood (notes/protocol.md).
import 'dart:math' as math;

import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analysis/sleep.dart';
import '../ring/protocol.dart';

const healthTypes = [
  HealthDataType.HEART_RATE,
  HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
  HealthDataType.STEPS,
  HealthDataType.SLEEP_SESSION,
  HealthDataType.BLOOD_OXYGEN,
];

class HealthExport {
  HealthExport(this.ringName, {Health? health}) : _health = health ?? Health();
  final String ringName;
  final Health _health;
  bool _configured = false;

  /// Older versions kept one marker for all types.
  String get _oldKey => 'healthExportedUntil_$ringName';
  String _key(HealthDataType t) => '${_oldKey}_${t.name}';

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  /// Health Connect must be installed (built in on Android 14+).
  Future<bool> available() async {
    await _configure();
    final s = await _health.getHealthConnectSdkStatus();
    return s == null || s == HealthConnectSdkStatus.sdkAvailable; // null on iOS
  }

  Future<bool> requestPermission() async {
    await _configure();
    return _health.requestAuthorization(
      healthTypes,
      permissions: [for (final _ in healthTypes) HealthDataAccess.WRITE],
    );
  }

  Future<bool> hasPermission() async {
    await _configure();
    return await _health.hasPermissions(
          healthTypes,
          permissions: [for (final _ in healthTypes) HealthDataAccess.WRITE],
        ) ??
        false;
  }

  /// Write everything newer than the last export. Returns (written, skipped) data points. Each type has its own
  /// marker. If all points of a type were skipped, as when its permission is missing, the next export tries them
  /// again; otherwise the skipped ones are left out for good.
  Future<(int, int)> export(List<Record> records) async {
    await _configure();
    final prefs = await SharedPreferences.getInstance();
    if (records.isEmpty) return (0, 0);
    final all = List.of(records)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final newest = all.last.timestamp;
    final since = {
      for (final t in healthTypes)
        t: prefs.getInt(_key(t)) ?? prefs.getInt(_oldKey) ?? 0,
    };
    bool isNew(Record r, HealthDataType t) => r.timestamp > since[t]!;
    var n = 0, skipped = 0;
    final written = <HealthDataType>{}, refused = <HealthDataType>{};
    Future<void> put(
      double v,
      HealthDataType t,
      DateTime start, [
      DateTime? end,
    ]) async {
      try {
        if (await _health.writeHealthData(
          value: v,
          type: t,
          startTime: start,
          endTime: end ?? start,
        )) {
          n++;
          written.add(t);
          return;
        }
        // Health Connect refused the value, or the permission is missing.
      } on Exception {
        // One bad point shouldn't stop the export.
      }
      skipped++;
      refused.add(t);
    }

    int? prevTs;
    for (final r in all) {
      final at = DateTime.fromMillisecondsSinceEpoch(r.timestamp * 1000);
      if (r.validHr != null && isNew(r, HealthDataType.HEART_RATE)) {
        await put(r.validHr!.toDouble(), HealthDataType.HEART_RATE, at);
      }
      if (r.validHrv != null &&
          isNew(r, HealthDataType.HEART_RATE_VARIABILITY_RMSSD)) {
        await put(
          r.validHrv!.toDouble(),
          HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
          at,
        );
      }
      if (r.validSpo2 != null && isNew(r, HealthDataType.BLOOD_OXYGEN)) {
        await put(r.validSpo2!.toDouble(), HealthDataType.BLOOD_OXYGEN, at);
      }
      if (r.steps > 0 && isNew(r, HealthDataType.STEPS)) {
        // steps were counted since the previous record (at most 10 minutes back)
        final from =
            prevTs != null &&
                r.timestamp - prevTs <= 600 &&
                prevTs < r.timestamp
            ? prevTs
            : r.timestamp - 60; // needs a non-empty interval
        await put(
          r.steps.toDouble(),
          HealthDataType.STEPS,
          DateTime.fromMillisecondsSinceEpoch(from * 1000),
          at,
        );
      }
      prevTs = r.timestamp;
    }

    // Sleep: nights that ended after the last export.
    final sleepSince = since[HealthDataType.SLEEP_SESSION]!;
    final firstNew = all.where((r) => r.timestamp > sleepSince).firstOrNull;
    final lastDay = DateTime.fromMillisecondsSinceEpoch(newest * 1000);
    for (
      var d = firstNew == null
          ? lastDay.add(
              const Duration(days: 1),
            ) // no new readings, no new night
          : DateTime.fromMillisecondsSinceEpoch(firstNew.timestamp * 1000);
      !d.isAfter(lastDay);
      d = d.add(const Duration(days: 1))
    ) {
      final s = estimateSleep(records, DateTime(d.year, d.month, d.day));
      if (s != null && s.end > sleepSince && s.end <= newest - 3600) {
        // only nights that are over (an hour without sleep after the end)
        await put(
          s.duration.inMinutes.toDouble(),
          HealthDataType.SLEEP_SESSION,
          DateTime.fromMillisecondsSinceEpoch(s.start * 1000),
          DateTime.fromMillisecondsSinceEpoch(s.end * 1000),
        );
      }
    }
    for (final t in healthTypes) {
      if (written.contains(t) || !refused.contains(t)) {
        // The newest reading can be older than one sent before.
        await prefs.setInt(_key(t), math.max(since[t]!, newest));
      }
    }
    return (n, skipped);
  }
}
