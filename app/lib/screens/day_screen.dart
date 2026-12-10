import 'package:flutter/material.dart';

import '../analysis/sleep.dart';
import '../ring/protocol.dart';
import '../ring/ring_controller.dart';
import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';

/// One day from the ring, as a tall drawer: last night's sleep estimate and charts for heart rate, HRV, skin
/// temperature and steps. The arrows by the title step through days.
void showDaySheet(BuildContext context, RingController ring) {
  final day = ValueNotifier(DateUtils.dateOnly(DateTime.now()));
  showBrandSheet<void>(
    context,
    title: 'Day',
    tall: true,
    titleTrailing: ValueListenableBuilder(
      valueListenable: day,
      builder: (context, d, _) {
        final today = DateUtils.dateOnly(DateTime.now());
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Day before',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => day.value = d.subtract(const Duration(days: 1)),
            ),
            IconButton(
              tooltip: 'Day after',
              icon: const Icon(Icons.chevron_right),
              onPressed: d == today
                  ? null
                  : () => day.value = d.add(const Duration(days: 1)),
            ),
          ],
        );
      },
    ),
    builder: (context) => ValueListenableBuilder(
      valueListenable: day,
      builder: (context, d, _) => _DayBody(ring: ring, day: d),
    ),
  ).whenComplete(day.dispose);
}

class _DayBody extends StatelessWidget {
  const _DayBody({required this.ring, required this.day});
  final RingController ring;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final start = day.millisecondsSinceEpoch ~/ 1000;
    final end = day.add(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000;
    final recs = ring.records
        .where((r) => r.timestamp >= start && r.timestamp < end)
        .toList();
    final sleep = estimateSleep(ring.records, day);
    final today = DateUtils.dateOnly(DateTime.now());
    String x(double v) => '${v.round().toString().padLeft(2, '0')}:00';
    List<(double, double)> pts(num? Function(Record) f) => [
      for (final r in recs)
        if (f(r) != null) ((r.timestamp - start) / 3600, f(r)!.toDouble()),
    ];
    final hourly = List<double>.filled(24, 0);
    for (final r in recs) {
      final h = (r.timestamp - start) ~/ 3600;
      if (h >= 0 && h < 24) hourly[h] += r.steps;
    }
    final total = hourly.fold<double>(0, (a, b) => a + b).round();

    Widget chart(
      String title,
      String unit,
      List<(double, double)> p, {
      int digits = 0,
    }) {
      if (p.isEmpty) return const SizedBox.shrink();
      final ys = p.map((e) => e.$2);
      final lo = ys.reduce((a, b) => a < b ? a : b);
      final hi = ys.reduce((a, b) => a > b ? a : b);
      return Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(title, style: Txt.rowTitle(color: c.ink)),
                ),
                Text(
                  'avg ${average(ys)!.toStringAsFixed(digits)} · ${lo.toStringAsFixed(digits)} to ${hi.toStringAsFixed(digits)} $unit',
                  style: Txt.meta(color: c.mute),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TimeLineChart(
              points: p,
              minX: 0,
              maxX: 24,
              gap: 20 / 60,
              digits: digits,
              unit: unit,
              xLabel: x,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          day == today ? 'Today, ${dayLabel(day)}' : dayLabel(day),
          style: Txt.rowTitle(color: c.mute),
        ),
        const SizedBox(height: 20),
        if (sleep == null)
          Text(
            'No sleep found for the night before. Wear the ring overnight and sync in the morning.',
            style: Txt.body(color: c.ink),
          )
        else
          _SleepSummary(sleep: sleep),
        if (recs.isEmpty) ...[
          const SizedBox(height: 32),
          Text('No data yet', style: Txt.section(color: c.ink)),
          const SizedBox(height: 6),
          const HandUnderline(width: 90),
          const SizedBox(height: 10),
          Text(
            'The ring sent nothing for this day. Readings appear after a sync while you wear it.',
            style: Txt.body(color: c.mute),
          ),
        ],
        chart('Heart rate', 'bpm', pts((r) => r.validHr)),
        chart('HRV (RMSSD)', 'ms', pts((r) => r.validHrv)),
        chart('Skin temperature', '°C', pts((r) => r.validSkinTemp), digits: 1),
        if (total > 0) ...[
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: Text('Steps', style: Txt.rowTitle(color: c.ink)),
              ),
              Text('$total in all', style: Txt.meta(color: c.mute)),
            ],
          ),
          const SizedBox(height: 12),
          Bars(
            values: hourly,
            labels: [
              for (var h = 0; h < 24; h++) h % 6 == 0 ? x(h.toDouble()) : '',
            ],
            height: 120,
            unit: 'steps',
          ),
        ],
      ],
    );
  }
}

class _SleepSummary extends StatelessWidget {
  const _SleepSummary({required this.sleep});
  final SleepEstimate sleep;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final s = sleep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stat(
          hoursMinutes(s.duration),
          'Time asleep, ${hm(s.start)} to ${hm(s.end)} · estimate',
          size: 56,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 28,
          runSpacing: 12,
          children: [
            if (s.lowestHr != null)
              Stat('${s.lowestHr}', 'Lowest HR', unit: 'bpm', size: 26),
            if (s.avgHrv != null)
              Stat('${s.avgHrv!.round()}', 'HRV', unit: 'ms', size: 26),
            if (s.avgSkinTemp != null)
              Stat(
                s.avgSkinTemp!.toStringAsFixed(1),
                'Skin temperature',
                unit: '°C',
                size: 26,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Divider(color: c.line),
      ],
    );
  }
}
