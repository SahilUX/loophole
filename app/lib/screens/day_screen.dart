import 'package:material_ui/material_ui.dart';

import '../analysis/sleep.dart';
import '../ring/protocol.dart';
import '../ring/ring_controller.dart';
import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import '../ui/page.dart';

/// One day from the ring, as its own page: the night before's sleep estimate and charts for heart rate, HRV,
/// skin temperature and steps. The arrows under the title step through days.
class DayScreen extends StatefulWidget {
  const DayScreen({super.key, required this.ring});
  final RingController ring;

  @override
  State<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<DayScreen> {
  DateTime _day = DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    return ListenableBuilder(
      listenable: widget.ring,
      builder: (context, _) => BrandPage(
        title: 'Day',
        children: [
          if (widget.ring.sampleMode) ...[
            const StatusChip('Sample data'),
            const SizedBox(height: 12),
          ],
          DateStepper(
            label: _day == today ? 'Today, ${dayLabel(_day)}' : dayLabel(_day),
            backLabel: 'Day before',
            nextLabel: 'Day after',
            onBack: () =>
                setState(() => _day = _day.subtract(const Duration(days: 1))),
            onNext: _day == today
                ? null
                : () =>
                      setState(() => _day = _day.add(const Duration(days: 1))),
          ),
          const SizedBox(height: 16),
          _DayBody(ring: widget.ring, day: _day),
        ],
      ),
    );
  }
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
        if (sleep == null)
          Text(
            'No sleep found for the night before. Wear the ring overnight and sync in the morning.',
            style: Txt.body(color: c.ink),
          )
        else
          _SleepSummary(sleep: sleep),
        if (recs.isEmpty)
          const EmptyState(
            icon: Icons.insights,
            title: 'No data yet',
            message: 'The ring sent nothing for this day. Readings appear after a sync while you wear it.',
          ),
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
      ],
    );
  }
}
