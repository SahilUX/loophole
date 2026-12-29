import 'package:material_ui/material_ui.dart';

import '../analysis/daily.dart';
import '../ring/clock.dart';
import '../ring/ring_controller.dart';
import '../ui/battery_sheet.dart';
import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import '../ui/haptics.dart';
import '../ui/page.dart';
import 'breathe_screen.dart';
import 'day_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.ring, required this.openSleep});
  final RingController ring;
  final VoidCallback openSleep;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ring,
      builder: (context, _) {
        final c = context.brand;
        final ns = nights(ring.records, days: 21);
        final today = DateUtils.dateOnly(DateTime.now());
        final last = ns.isNotEmpty && ns.last.day == today ? ns.last : null;
        final rec = last == null ? null : recovery(ns, last);
        final start = today.millisecondsSinceEpoch ~/ 1000;
        final todays = ring.records.where((r) => r.timestamp >= start).toList();
        final hr = [
          for (final r in todays)
            if (r.validHr != null) r.validHr!.toDouble(),
        ];
        final hrv = [
          for (final r in todays)
            if (r.validHrv != null) r.validHrv!.toDouble(),
        ];
        final temp = [
          for (final r in todays)
            if (r.validSkinTemp != null) r.validSkinTemp!,
        ];
        final hourlySteps = List<double>.filled(24, 0);
        for (final r in todays) {
          final h = (r.timestamp - start) ~/ 3600;
          if (h >= 0 && h < 24) hourlySteps[h] += r.steps;
        }
        final steps = hourlySteps.fold<double>(0, (a, b) => a + b).round();
        final base = last == null ? null : baselineBefore(ns, last);
        void openDay() => pushPage<void>(
          context,
          title: 'Day',
          builder: (_) => DayScreen(ring: ring),
        );

        final tiles = _Tiles(
          onTap: openDay,
          tiles: [
            (
              Icons.favorite_border,
              'Heart rate',
              average(hr)?.round().toString(),
              'bpm',
              hr,
              'average today',
            ),
            (
              Icons.monitor_heart_outlined,
              'HRV',
              average(hrv)?.round().toString(),
              'ms',
              hrv,
              'average today',
            ),
            (
              Icons.thermostat,
              'Skin temperature',
              average(temp)?.toStringAsFixed(1),
              '°C',
              temp,
              base?.skinTemp != null && average(temp) != null
                  ? '${signed(average(temp)! - base!.skinTemp!, 1)} °C vs usual'
                  : 'average today',
            ),
            (
              Icons.directions_walk,
              'Steps',
              todays.isEmpty ? null : '$steps',
              '',
              hourlySteps,
              'so far today',
            ),
          ],
        );

        final hero = _RecoveryBlock(
          rec: rec,
          last: last,
          onTap: openSleep,
          onInfo: () => showRecoveryInfo(context),
        );

        final clockNote = clockWarning(ring.clockOffset ?? 0);
        Future<void> sync() async => Haptics.result(await ring.sync());

        return BrandPage(
          title: 'Today',
          maxWidth: 1040,
          // Always set, so the scroll view isn't rebuilt (and scrolled to the top) when the link changes.
          onRefresh: () async {
            if (ring.connected) await sync();
          },
          action: BarAction(
            icon: Icons.sync,
            label: ring.syncing ? 'Syncing' : 'Sync now',
            busy: ring.syncing,
            onPressed: ring.connected ? sync : null,
          ),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                LinkChip(link: ring.link),
                if (ring.sampleMode) const StatusChip('Sample data'),
                Text(
                  ring.records.isEmpty
                      ? 'No readings yet'
                      : 'Last reading ${hm(ring.records.last.timestamp)}',
                  style: Txt.meta(color: c.mute),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (ring.message != null) ...[
              ErrorBox(
                ring.message!,
                onRetry: ring.connected && ring.syncRetries ? sync : null,
              ),
              const SizedBox(height: 16),
            ],
            if (clockNote != null) ...[
              Text(clockNote, style: Txt.body(color: c.mute)),
              const SizedBox(height: 16),
            ],
            if (ring.syncing && ring.records.isEmpty) ...[
              const ProgressLine(
                label: 'First sync. Loophole reads everything the ring still holds, which can take a few minutes.',
              ),
              const SizedBox(height: 20),
            ],
            Columns(
              left: [
                hero,
                if (rec != null && !rec.baseline.ready)
                  _Learning(nights: rec.baseline.nights),
                const SizedBox(height: 20),
                tiles,
              ],
              right: [
                const SizedBox(height: 8),
                _LiveAndBattery(ring: ring),
                const SizedBox(height: 16),
                ListRow(
                  leading: Icons.air,
                  title: 'Breathwork',
                  subtitle: ring.connected
                      ? 'Paced breathing with live heart rate'
                      : 'Needs the ring connected',
                  chevron: true,
                  enabled: ring.connected,
                  onTap: () => pushPage<void>(
                    context,
                    title: 'Breathwork',
                    builder: (_) => BreatheScreen(ring: ring),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The ring's link as a status chip (1f.13): Connected in the accent, Connecting or Searching neutral, No ring
/// in danger.
class LinkChip extends StatelessWidget {
  const LinkChip({super.key, required this.link});
  final LinkState link;

  @override
  Widget build(BuildContext context) {
    final (label, kind) = switch (link) {
      LinkState.connected => ('Connected', ChipKind.accent),
      LinkState.connecting => ('Connecting', ChipKind.neutral),
      LinkState.searching => ('Searching', ChipKind.neutral),
      LinkState.noRing => ('No ring', ChipKind.danger),
    };
    return Semantics(
      label: 'Ring: $label',
      liveRegion: true,
      excludeSemantics: true,
      child: StatusChip(label, kind: kind),
    );
  }
}

class _RecoveryBlock extends StatelessWidget {
  const _RecoveryBlock({
    required this.rec,
    required this.last,
    required this.onTap,
    required this.onInfo,
  });
  final Recovery? rec;
  final Night? last;
  final VoidCallback onTap, onInfo;

  @override
  Widget build(BuildContext context) {
    const ink = Brand.onAccent;
    final muted = Brand.black.withValues(alpha: 0.72);
    final r = rec;
    return HeroBlock(
      onTap: onTap,
      label: r == null
          ? 'Recovery score, experimental: not yet. Opens Sleep.'
          : 'Recovery score, experimental: ${r.score}, ${r.label}. Opens Sleep.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Recovery',
                      style: Txt.text(18, weight: FontWeight.w800, color: ink),
                    ),
                    const _OnAmberChip('Experimental'),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'About the recovery score',
                onPressed: onInfo,
                icon: const Icon(Icons.info_outline, color: ink),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(r == null ? '–' : '${r.score}', style: Txt.hero(color: ink)),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  r?.label ?? 'Not yet',
                  style: Txt.text(22, weight: FontWeight.w800, color: ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (r == null || last == null)
            Text(
              'Wear your ring to bed. If it records the night, an experimental score appears here. '
              'It hasn\'t been checked against a real night.',
              style: Txt.body(color: ink),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stat(
                    hoursMinutes(last!.sleep.duration),
                    'Time asleep',
                    size: 24,
                    color: ink,
                    muteColor: muted,
                  ),
                ),
                Expanded(
                  child: Stat(
                    r.hrvDelta == null
                        ? '${last!.hrv?.round() ?? '–'}'
                        : signed(r.hrvDelta),
                    r.hrvDelta == null ? 'HRV' : 'HRV vs usual',
                    unit: 'ms',
                    size: 24,
                    color: ink,
                    muteColor: muted,
                  ),
                ),
                Expanded(
                  child: Stat(
                    r.hrDelta == null
                        ? '${last!.lowestHr ?? '–'}'
                        : signed(r.hrDelta),
                    r.hrDelta == null ? 'Lowest HR' : 'Low HR vs usual',
                    unit: 'bpm',
                    size: 24,
                    color: ink,
                    muteColor: muted,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Learning extends StatelessWidget {
  const _Learning({required this.nights});
  final int nights;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final left = 3 - nights;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: i < nights ? Brand.amber : c.fill,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text('Learning your baseline', style: Txt.rowTitle(color: c.ink)),
          const SizedBox(height: 4),
          Text(
            left == 1
                ? 'One more night to go. Until then, "vs usual" has little to go on.'
                : '$left more nights to go. Until then, "vs usual" has little to go on.',
            style: Txt.meta(color: c.mute),
          ),
        ],
      ),
    );
  }
}

typedef _TileData = (
  IconData icon,
  String label,
  String? value,
  String unit,
  List<double> spark,
  String note,
);

/// Four numbers with no container: icon, value, label under it, a small line of the day.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.tiles, required this.onTap});
  final List<_TileData> tiles;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    Widget tile(_TileData t) {
      final (icon, label, value, unit, spark, note) = t;
      return PressFill(
        label: '$label: ${value ?? 'no reading'} $unit, $note. Opens the day.',
        onTap: onTap,
        bleed: 8,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 22, color: c.ink),
                  const Spacer(),
                  if (spark.length > 1 && value != null)
                    SizedBox(width: 60, height: 22, child: Sparkline(spark)),
                ],
              ),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value ?? '–',
                      style: Txt.big(color: c.ink),
                    ),
                    if (unit.isNotEmpty && value != null)
                      TextSpan(
                        text: ' $unit',
                        style: Txt.text(
                          15,
                          weight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(label, style: Txt.rowTitle(color: c.ink)),
              Text(note, style: Txt.meta(color: c.mute)),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var row = 0; row < tiles.length; row += 2) ...[
          if (row > 0) const SizedBox(height: 4),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tile(tiles[row])),
                const SizedBox(width: 24),
                Expanded(child: tile(tiles[row + 1])),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _LiveAndBattery extends StatelessWidget {
  const _LiveAndBattery({required this.ring});
  final RingController ring;

  Future<void> _measure() async {
    if (!ring.canStartSensor) return;
    Haptics.commit();
    if (await ring.startLiveHr() == false) Haptics.error();
  }

  void _stop() {
    Haptics.commit();
    ring.stopLiveHr();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final hr = ring.liveRunning ? ring.liveHr?.hr : null;
    final s = ring.state;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 6,
          child: Column(
            children: [
              Semantics(
                liveRegion: ring.liveRunning,
                label: hr == null
                    ? 'Live heart rate: not measuring'
                    : 'Live heart rate $hr beats per minute',
                excludeSemantics: true,
                child: TickDial(
                  value: hr?.toDouble(),
                  min: 40,
                  max: 160,
                  size: 160,
                  center: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hr == null ? '–' : '$hr',
                        style: Txt.display(40, color: c.ink),
                      ),
                      Text(
                        ring.liveRunning ? 'bpm, live' : 'Heart rate',
                        style: Txt.meta(color: c.mute),
                      ),
                    ],
                  ),
                ),
              ),
              TextAction(
                ring.liveRunning ? 'Stop' : 'Measure',
                icon: ring.liveRunning ? Icons.stop : Icons.favorite_border,
                onPressed: ring.liveRunning
                    ? (ring.connected ? _stop : null)
                    : (ring.canStartSensor ? _measure : null),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 4,
          child: PressFill(
            label: s == null
                ? 'Ring battery details'
                : 'Ring battery details: ${s.batteryPct}%, ${ring.batteryEstimate.label}',
            bleed: 0,
            onTap: () => showBatterySheet(context, ring),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  BatteryRing(
                    pct: s?.batteryPct,
                    charging: s?.charging ?? false,
                    size: 96,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s == null ? 'Ring battery' : ring.batteryEstimate.label,
                    textAlign: TextAlign.center,
                    style: Txt.meta(color: c.mute),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Experimental" on the amber hero: a status chip in ink so it reads on the accent.
class _OnAmberChip extends StatelessWidget {
  const _OnAmberChip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: 24,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: Brand.black,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Center(
      widthFactor: 1,
      child: Text(
        text,
        style: Txt.label(color: Brand.amber, weight: FontWeight.w800),
      ),
    ),
  );
}

/// The info button on the recovery block.
void showRecoveryInfo(BuildContext context) => showBrandSheet<void>(
  context,
  title: 'Recovery (experimental)',
  builder: (context) {
    final c = context.brand;
    Widget p(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(t, style: Txt.body(color: c.ink)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        p(
          'The score compares last night with your usual nights: the lowest heart rate, HRV, skin temperature '
          'and how long you slept. It is Loophole\'s own method, not Ultrahuman\'s.',
        ),
        p(
          'It needs three nights before "usual" means anything, and it hasn\'t been checked against a real '
          'night. Treat it as a curiosity.',
        ),
        p('It is not medical advice and not for health decisions.'),
      ],
    );
  },
);
