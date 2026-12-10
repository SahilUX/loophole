import 'package:flutter/material.dart';

import '../analysis/daily.dart';
import '../ring/ring_controller.dart';
import '../ui/battery_sheet.dart';
import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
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
        void openDay() => showDaySheet(context, ring);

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

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: c.ink,
            backgroundColor: c.ground,
            onRefresh: ring.sync,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 32),
              children: [
                Readable(
                  max: 1040,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ScreenTitle(
                        _greeting(),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LinkChip(link: ring.link),
                            _SyncButton(ring: ring),
                          ],
                        ),
                      ),
                      if (ring.message != null) ...[
                        AlertBlock(ring.message!),
                        const SizedBox(height: 16),
                      ],
                      if (ring.syncing && ring.records.isEmpty) ...[
                        const _FirstSync(),
                        const SizedBox(height: 16),
                      ],
                      Columns(
                        left: [
                          hero,
                          if (rec != null && !rec.baseline.ready)
                            _Learning(nights: rec.baseline.nights),
                          const SizedBox(height: 28),
                          tiles,
                        ],
                        right: [
                          const SizedBox(height: 8),
                          _LiveAndBattery(ring: ring),
                          const SizedBox(height: 8),
                          const Divider(),
                          BrandRow(
                            leading: Icons.air,
                            title: 'Breathwork',
                            subtitle: 'Paced breathing with live heart rate',
                            chevron: true,
                            enabled: ring.connected,
                            onTap: () => showBreatheSheet(context, ring),
                          ),
                          const Divider(),
                          const SizedBox(height: 16),
                          Text(
                            ring.records.isEmpty
                                ? 'No readings yet'
                                : 'Last reading ${hm(ring.records.last.timestamp)}',
                            textAlign: TextAlign.center,
                            style: Txt.meta(color: c.mute),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    return h < 5
        ? 'Good night'
        : h < 12
        ? 'Good morning'
        : h < 18
        ? 'Good afternoon'
        : 'Good evening';
  }
}

/// Connected (lime), Connecting or Searching (a pulsing dot), No ring.
class LinkChip extends StatefulWidget {
  const LinkChip({super.key, required this.link});
  final LinkState link;

  @override
  State<LinkChip> createState() => _LinkChipState();
}

class _LinkChipState extends State<LinkChip>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final waiting =
        widget.link == LinkState.connecting ||
        widget.link == LinkState.searching;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (waiting && !reduce) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
    }
    final (label, fill, fg) = switch (widget.link) {
      LinkState.connected => ('Connected', Brand.lime, Brand.onAccent),
      LinkState.connecting => ('Connecting', c.fill, c.ink),
      LinkState.searching => ('Searching', c.fill, c.ink),
      LinkState.noRing => ('No ring', c.fill, c.mute),
    };
    return Semantics(
      label: 'Ring: $label',
      excludeSemantics: true,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (waiting)
              FadeTransition(
                opacity: Tween(begin: 0.25, end: 1.0).animate(_pulse),
                child: Icon(Icons.circle, size: 8, color: fg),
              )
            else
              Icon(Icons.circle, size: 8, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: Txt.text(13, weight: FontWeight.w700, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncButton extends StatefulWidget {
  const _SyncButton({required this.ring});
  final RingController ring;

  @override
  State<_SyncButton> createState() => _SyncButtonState();
}

class _SyncButtonState extends State<_SyncButton>
    with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ring = widget.ring;
    if (ring.syncing && !MediaQuery.disableAnimationsOf(context)) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.reset();
    }
    return IconButton(
      tooltip: ring.syncing ? 'Syncing' : 'Sync now',
      onPressed: ring.connected && !ring.syncing ? ring.sync : null,
      icon: RotationTransition(
        turns: Tween(begin: 0.0, end: -1.0).animate(_spin),
        child: const Icon(Icons.sync),
      ),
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
                    const BrandTag('Experimental'),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: 'About the recovery score',
                child: InkResponse(
                  onTap: onInfo,
                  radius: 22,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.info_outline, color: ink),
                  ),
                ),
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
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ScoreGauge(score: r?.score, size: 64),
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
                      color: i < nights ? c.ink : c.fill,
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
          const HandUnderline(width: 100),
          const SizedBox(height: 6),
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

class _FirstSync extends StatelessWidget {
  const _FirstSync();

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: c.ink),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'First sync. Loophole reads everything the ring still holds, which can take a few minutes.',
              style: Txt.body(color: c.ink),
            ),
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
      return Semantics(
        button: true,
        label: '$label: ${value ?? 'no reading'} $unit, $note. Opens the day.',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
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
        ),
      );
    }

    return Column(
      children: [
        for (var row = 0; row < tiles.length; row += 2) ...[
          if (row > 0) const Divider(),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tile(tiles[row])),
                VerticalDivider(width: 33, color: c.line),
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
              QuietButton(
                ring.liveRunning ? 'Stop' : 'Measure',
                icon: ring.liveRunning ? Icons.stop : Icons.favorite_border,
                onPressed: !ring.connected
                    ? null
                    : (ring.liveRunning ? ring.stopLiveHr : ring.startLiveHr),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 4,
          child: Semantics(
            button: true,
            label: 'Ring battery details',
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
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
        ),
      ],
    );
  }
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
        const BrandTag('Experimental'),
        const SizedBox(height: 16),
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
