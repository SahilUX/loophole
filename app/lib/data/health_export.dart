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

/// Refused nights beyond this many are given up, oldest first.
const _maxRefusedNights = 14;

class HealthExport {
  HealthExport(this.ringName, {Health? health}) : _health = health ?? Health();
  final String ringName;
  final Health _health;
  bool _configured = false;

  /// Older versions kept one marker for all types.
  String get _oldKey => 'healthExportedUntil_$ringName';
  String _key(HealthDataType t) => '${_oldKey}_${t.name}';
  String get _sleepKey => 'healthSleepUntil_$ringName';
  String get _refusedNightsKey => 'healthSleepRefused_$ringName';
  String get _ringTagKey => 'healthRingTag_$ringName';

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
  /// written. Each type has its own marker, which waits while the type isn't allowed. If all points of a type were
  /// skipped, the next export tries them again; otherwise the skipped ones are left out for good. A refused night is
  /// tried again until more than 14 are waiting.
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
    final all = List.of(records)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final newest = all.last.timestamp;
    final oldSince = prefs.getInt(_oldKey) ?? 0;
    final since = {
      for (final t in healthTypes) t: prefs.getInt(_key(t)) ?? oldSince,
    };
    bool isNew(Record r, HealthDataType t) => r.timestamp > since[t]!;
    // Versions without [_sleepKey] wrote only nights that had ended an hour before their last export.
    var sleepUntil =
        prefs.getInt(_sleepKey) ??
        math.max(0, since[HealthDataType.SLEEP_SESSION]! - _nightOver);
    await prefs.setInt(_sleepKey, sleepUntil);
    var n = 0, skipped = 0;
    final written = <HealthDataType>{}, refused = <HealthDataType>{};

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
      try {
        // False when Health Connect refuses the value or the permission is missing.
        if (await _health.writeHealthData(
          value: v,
          type: t,
          startTime: start,
          endTime: end ?? start,
          clientRecordId: id,
          clientRecordVersion: version?.toDouble(),
        )) {
          n++;
          written.add(t);
          return true;
        }
      } on Exception {
        // One bad point shouldn't stop the export.
      }
      skipped++;
      refused.add(t);
      return false;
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
          end: at,
        );
      }
      prevTs = r.timestamp;
    }

    for (final t in allowed.where((t) => t != HealthDataType.SLEEP_SESSION)) {
      if (written.contains(t) || !refused.contains(t)) {
        // The newest reading can be older than one sent before.
        await prefs.setInt(_key(t), math.max(since[t]!, newest));
      }
    }
    if (!allowed.contains(HealthDataType.SLEEP_SESSION)) return (n, skipped);

    // Sleep has its own marker, because a night is written later than its readings: once an hour has passed since
    // its end. Refused nights are kept apart, so that one never accepted doesn't hold up the nights after it.
    final refusedNights = {...?prefs.getStringList(_refusedNightsKey)};
    final from = DateTime.fromMillisecondsSinceEpoch(
      math.max(all.first.timestamp, sleepUntil) * 1000,
    );
    final lastDay = DateTime.fromMillisecondsSinceEpoch(newest * 1000);
    final days = {
      for (final night in refusedNights) DateTime.parse(night),
      for (
        var d = DateTime(from.year, from.month, from.day);
        !d.isAfter(lastDay);
        d = DateTime(d.year, d.month, d.day + 1)
      )
        d,
    }.toList()..sort();
    final ringTag = await _ringTag(prefs);
    for (final d in days) {
      final night = d.toString().substring(0, 10);
      final again = refusedNights.contains(night);
      final s = estimateSleep(records, d);
      if (s == null ||
          s.end <= sleepUntil && !again ||
          s.end > newest - _nightOver) {
        continue;
      }
      // The longest rest so far can turn out to be an evening on the sofa, or half of a broken night. Health Connect
      // keeps one session per id, the one with the highest version, so a longer rest that ends later replaces it.
      final ok = await put(
        s.duration.inMinutes.toDouble(),
        HealthDataType.SLEEP_SESSION,
        DateTime.fromMillisecondsSinceEpoch(s.start * 1000),
        end: DateTime.fromMillisecondsSinceEpoch(s.end * 1000),
        id: 'sleep-$ringTag-$night',
        version: s.end,
      );
      // The refusal is saved before the marker passes the night.
      if (ok ? refusedNights.remove(night) : refusedNights.add(night)) {
        final kept = refusedNights.toList()..sort();
        await prefs.setStringList(
          _refusedNightsKey,
          kept.sublist(math.max(0, kept.length - _maxRefusedNights)),
        );
      }
      sleepUntil = math.max(sleepUntil, s.end);
      await prefs.setInt(_sleepKey, sleepUntil);
    }
    return (n, skipped);
  }

  /// Tells two rings worn on the same night apart in Health Connect. Random, because other apps can read the ids there
  /// and the ring's name holds its hardware address.
  Future<String> _ringTag(SharedPreferences prefs) async {
    final saved = prefs.getString(_ringTagKey);
    if (saved != null) return saved;
    final tag = math.Random.secure().nextInt(1 << 32).toRadixString(16);
    await prefs.setString(_ringTagKey, tag);
    return tag;
  }
}
