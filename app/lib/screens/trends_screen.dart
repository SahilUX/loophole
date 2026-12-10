import 'package:flutter/material.dart';

import '../analysis/daily.dart';
import '../ring/ring_controller.dart';
import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import 'chart_sheet.dart';

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key, required this.ring});
  final RingController ring;

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ring,
      builder: (context, _) {
        final c = context.brand;
        final recs = widget.ring.records;
        final ns = nights(recs, days: _days);
        final totals = dailyTotals(recs, days: _days);
        final first = DateUtils.dateOnly(DateTime.now())
            .subtract(Duration(days: _days - 1));
        double x(DateTime d) => d.difference(first).inHours / 24;
        String label(double v) {
          final d = first.add(Duration(days: v.round()));
          return '${d.day}/${d.month}';
        }

        String day(double v) => dayLabel(first.add(Duration(days: v.round())));

        Widget nightly(
          String title,
          String unit,
          double? Function(Night) f, {
          int digits = 0,
        }) {
          final pts = [
            for (final n in ns)
              if (f(n) != null) (x(n.day), f(n)!),
          ];
          final avg = average(pts.map((p) => p.$2));
          return _Trend(
            title: title,
            meta: avg == null
                ? unit
                : 'avg ${avg.toStringAsFixed(digits)} $unit',
            onOpen: () => showChartSheet(
              context,
              title: title,
              unit: unit,
              points: pts,
              minX: 0,
              maxX: (_days - 1).toDouble(),
              xLabel: day,
              digits: digits,
            ),
            child: TimeLineChart(
              points: pts,
              minX: 0,
              maxX: (_days - 1).toDouble(),
              digits: digits,
              unit: unit,
              gap: 1.5, // connect consecutive nights only
              xLabel: label,
              xTicks: _days == 7 ? 3 : 4,
              height: 130,
            ),
          );
        }

        final sleepAvg = average(
          ns.map((n) => n.sleep.duration.inMinutes.toDouble()),
        );
        final stepsAvg = average(
          totals.where((t) => t.steps > 0).map((t) => t.steps.toDouble()),
        );

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 32),
            children: [
              Readable(
                max: 1040,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ScreenTitle(
                      'Trends',
                      trailing: Segmented<int>(
                        values: const [7, 30],
                        labels: const ['7 d', '30 d'],
                        selected: _days,
                        onChanged: (d) => setState(() => _days = d),
                      ),
                    ),
                    if (ns.isEmpty) ...[
                      Text(
                        'No nights yet',
                        style: Txt.display(32, color: c.ink),
                      ),
                      const SizedBox(height: 6),
                      const HandUnderline(),
                      const SizedBox(height: 12),
                      Text(
                        'Nightly trends appear after a few nights wearing the ring.',
                        style: Txt.body(color: c.ink),
                      ),
                    ] else ...[
                      Stat(
                        hoursMinutes(Duration(minutes: sleepAvg?.round() ?? 0)),
                        'Average sleep, ${ns.length} ${ns.length == 1 ? 'night' : 'nights'} · estimate',
                        size: 64,
                      ),
                      const SizedBox(height: 4),
                      nightly(
                        'Sleep',
                        'h',
                        (n) => n.sleep.duration.inMinutes / 60,
                        digits: 1,
                      ),
                    ],
                    Columns(
                      left: [
                        if (ns.isNotEmpty) ...[
                          nightly(
                            'Lowest heart rate',
                            'bpm',
                            (n) => n.lowestHr?.toDouble(),
                          ),
                          nightly('Overnight HRV', 'ms', (n) => n.hrv),
                          nightly(
                            'Skin temperature',
                            '°C',
                            (n) => n.skinTemp,
                            digits: 1,
                          ),
                        ],
                      ],
                      right: [
                        _Trend(
                          title: 'Steps',
                          meta: stepsAvg == null
                              ? null
                              : 'avg ${stepsAvg.round()} a day',
                          child: Bars(
                            values: [
                              for (final t in totals) t.steps.toDouble(),
                            ],
                            labels: [
                              for (final (i, t) in totals.indexed)
                                _days == 7
                                    ? weekdays[t.day.weekday - 1].substring(
                                        0,
                                        2,
                                      )
                                    : (i % 5 == 0 ? '${t.day.day}' : ''),
                            ],
                            selected: totals.length - 1,
                            unit: 'steps',
                            height: 130,
                          ),
                        ),
                        _Trend(
                          title: 'Time wearing the ring',
                          meta: 'last 7 days',
                          child: Column(
                            children: [
                              for (final d in totals.reversed.take(7))
                                _WornRow(
                                  label: weekdays[d.day.weekday - 1],
                                  hours: d.worn.inMinutes / 60,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Trend extends StatelessWidget {
  const _Trend({
    required this.title,
    required this.child,
    this.meta,
    this.onOpen,
  });
  final String title;
  final String? meta;
  final Widget child;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: onOpen != null,
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title, style: Txt.rowTitle(color: c.ink)),
                    ),
                    if (meta != null)
                      Text(meta!, style: Txt.meta(color: c.mute)),
                    if (onOpen != null)
                      Icon(Icons.chevron_right, color: c.mute),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// A day's worn time as a thin ink bar out of 24 hours.
class _WornRow extends StatelessWidget {
  const _WornRow({required this.label, required this.hours});
  final String label;
  final double hours;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Semantics(
      label:
          '$label: ${hours == 0 ? 'not worn' : '${hours.toStringAsFixed(1)} hours'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Text(label, style: Txt.meta(color: c.mute)),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    Container(height: 8, color: c.fill),
                    FractionallySizedBox(
                      widthFactor: (hours / 24).clamp(0, 1),
                      child: Container(height: 8, color: c.ink),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 56,
              child: Text(
                hours == 0 ? '–' : '${hours.toStringAsFixed(1)} h',
                textAlign: TextAlign.right,
                style: Txt.text(14, weight: FontWeight.w700, color: c.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
