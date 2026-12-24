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

/// A night is over when this many seconds have passed since its end.
const _nightOver = 3600;

class HealthExport {
  HealthExport(this.ringName, {Health? health}) : _health = health ?? Health();
  final String ringName;
  final Health _health;
  bool _configured = false;

  String get _key => 'healthExportedUntil_$ringName';
  String get _sleepKey => 'healthSleepUntil_$ringName';

  /// One export at a time: two that read the same markers would write the same readings twice.
  static Future<void> _last = Future.value();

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

  /// Which of [healthTypes] may be written: the person can allow only some of them.
  Future<Set<HealthDataType>> _allowed() async {
    final allowed = <HealthDataType>{};
    for (final type in healthTypes) {
      final granted = await _health.hasPermissions(
        [type],
        permissions: [HealthDataAccess.WRITE],
      );
      if (granted ?? false) allowed.add(type);
    }
    return allowed;
  }

  /// Write everything newer than the last export. Returns (written, skipped) data points, or null when nothing may be
  /// written. If all readings were skipped, the next export tries them again; otherwise the skipped ones are left out
  /// for good, and so are readings of a type that isn't allowed. A refused night is always tried again, and nights
  /// wait until sleep is allowed.
  Future<(int, int)?> export(List<Record> records) {
    final run = _last.then((_) => _export(records));
    _last = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<(int, int)?> _export(List<Record> records) async {
    if (records.isEmpty) return (0, 0);
    await _configure();
    final allowed = await _allowed();
    if (allowed.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final since = prefs.getInt(_key) ?? 0;
    // Versions without a sleep marker wrote only nights that had ended an hour before their last export.
    var sleepUntil = prefs.getInt(_sleepKey) ?? math.max(0, since - _nightOver);
    await prefs.setInt(_sleepKey, sleepUntil);
    final fresh = records.where((r) => r.timestamp > since).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    var n = 0, skipped = 0;

    /// True unless a write that was tried failed.
    Future<bool> put(
      double v,
      HealthDataType t,
      DateTime start, {
      DateTime? end,
      String? id,
      int? version,
    }) async {
      if (!allowed.contains(t)) return true;
      var written = false;
      try {
        // False when Health Connect refuses the value or the permission is missing.
        written = await _health.writeHealthData(
          value: v,
          type: t,
          startTime: start,
          endTime: end ?? start,
          clientRecordId: id,
          clientRecordVersion: version?.toDouble(),
        );
      } on Exception {
        // One bad point shouldn't stop the export.
      }
      if (written) {
        n++;
      } else {
        skipped++;
      }
      return written;
    }

    int? prevTs;
    for (final r in fresh) {
      final at = DateTime.fromMillisecondsSinceEpoch(r.timestamp * 1000);
      if (r.validHr != null) {
        await put(r.validHr!.toDouble(), HealthDataType.HEART_RATE, at);
      }
      if (r.validHrv != null) {
        await put(
          r.validHrv!.toDouble(),
          HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
          at,
        );
      }
      if (r.validSpo2 != null) {
        await put(r.validSpo2!.toDouble(), HealthDataType.BLOOD_OXYGEN, at);
      }
      if (r.steps > 0) {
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
          end: at,
        );
      }
      prevTs = r.timestamp;
    }

    if (fresh.isNotEmpty && (n > 0 || skipped == 0)) {
      await prefs.setInt(_key, fresh.last.timestamp);
    }

    // Sleep has its own marker, because a night is written later than its readings: once an hour has passed since
    // its end.
    if (!allowed.contains(HealthDataType.SLEEP_SESSION)) return (n, skipped);
    final times = records.map((r) => r.timestamp);
    final last = times.reduce(math.max);
    final first = DateTime.fromMillisecondsSinceEpoch(
      math.max(times.reduce(math.min), sleepUntil) * 1000,
    );
    final lastDay = DateTime.fromMillisecondsSinceEpoch(last * 1000);
    for (
      var d = DateTime(first.year, first.month, first.day);
      !d.isAfter(lastDay);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      final s = estimateSleep(records, d);
      if (s == null || s.end <= sleepUntil || s.end > last - _nightOver) {
        continue;
      }
      // The longest rest so far can turn out to be an evening on the sofa, or half of a broken night. Health Connect
      // keeps one session per id, the one with the highest version, so a longer rest that ends later replaces it.
      final written = await put(
        s.duration.inMinutes.toDouble(),
        HealthDataType.SLEEP_SESSION,
        DateTime.fromMillisecondsSinceEpoch(s.start * 1000),
        end: DateTime.fromMillisecondsSinceEpoch(s.end * 1000),
        id: 'sleep-${d.toString().substring(0, 10)}',
        version: s.end,
      );
      if (!written) {
        break; // later nights wait, so the marker never passes this one
      }
      sleepUntil = s.end;
      await prefs.setInt(_sleepKey, sleepUntil);
    }
    return (n, skipped);
  }
}
