// Charts and gauges in the brand: ink lines, amber for the highlighted mark, no colour per metric.
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'brand.dart';

/// Line chart over a time axis; breaks the line where points are more than [gap] apart. Touch reads a value.
class TimeLineChart extends StatelessWidget {
  const TimeLineChart({
    super.key,
    required this.points,
    required this.minX,
    required this.maxX,
    this.height = 150,
    this.digits = 0,
    this.unit = '',
    this.xLabel,
    this.xTicks = 4,
    this.gap = 20 * 60,
    this.baseline,
    this.touch = true,
  });
  final List<(double, double)> points; // (x, y)
  final double minX, maxX;
  final double height;
  final int digits;
  final String unit;
  final String Function(double x)? xLabel;
  final int xTicks;
  final double gap;
  final double? baseline;
  final bool touch;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text('No readings', style: Txt.meta(color: c.mute)),
        ),
      );
    }
    final ys = [...points.map((p) => p.$2), ?baseline];
    final lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    final pad = (hi - lo).abs() < 1 ? 1.0 : (hi - lo) * 0.18;
    final segs = <List<(double, double)>>[];
    for (final p in points) {
      if (segs.isEmpty || p.$1 - segs.last.last.$1 > gap) {
        segs.add([p]);
      } else {
        segs.last.add(p);
      }
    }
    final label = Txt.text(12, color: c.mute);
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: lo - pad,
          maxY: hi + pad,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          extraLinesData: baseline == null
              ? null
              : ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: baseline!,
                      color: c.mute,
                      strokeWidth: 1.2,
                      dashArray: [5, 4],
                    ),
                  ],
                ),
          lineTouchData: LineTouchData(
            enabled: touch,
            handleBuiltInTouches: touch,
            getTouchedSpotIndicator: (bar, idx) => [
              for (final _ in idx)
                TouchedSpotIndicatorData(
                  FlLine(color: c.mute, strokeWidth: 1),
                  FlDotData(
                    getDotPainter: (s, p, b, i) => FlDotCirclePainter(
                      radius: 6,
                      color: Brand.amber,
                      strokeColor: Brand.black,
                      strokeWidth: 2,
                    ),
                  ),
                ),
            ],
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => c.ink,
              tooltipBorderRadius: BorderRadius.circular(12),
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${s.y.toStringAsFixed(digits)} $unit'
                    '${xLabel == null ? '' : '\n${xLabel!(s.x)}'}',
                    Txt.text(13, weight: FontWeight.w700, color: c.onInk),
                  ),
              ],
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                getTitlesWidget: (v, m) => v == m.max || v == m.min
                    ? const SizedBox.shrink()
                    : Text(v.toStringAsFixed(digits), style: label),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: xLabel != null,
                reservedSize: 24,
                interval: (maxX - minX) / xTicks,
                getTitlesWidget: (v, m) => v == maxX || v == minX
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(xLabel!(v), style: label),
                      ),
              ),
            ),
          ),
          lineBarsData: [
            for (final seg in segs)
              LineChartBarData(
                spots: [for (final p in seg) FlSpot(p.$1, p.$2)],
                color: c.ink,
                barWidth: 2,
                isCurved: false,
                dotData: FlDotData(
                  show: seg.length < 3,
                  getDotPainter: (s, p, b, i) =>
                      FlDotCirclePainter(radius: 3, color: c.ink),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bars, ink; the [selected] bar is amber. Tapping a bar calls [onTap] with its index.
class Bars extends StatelessWidget {
  const Bars({
    super.key,
    required this.values,
    required this.labels,
    this.selected,
    this.onTap,
    this.height = 150,
    this.unit = '',
    this.digits = 0,
    this.showAxis = false,
    this.axisLabel,
  });
  final List<double> values;
  final List<String> labels; // '' hides one
  final int? selected;
  final ValueChanged<int>? onTap;
  final double height;
  final String unit;
  final int digits;
  final bool showAxis;
  final String Function(double v)? axisLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final label = Txt.text(12, color: c.mute);
    final width = values.length > 20 ? 6.0 : (values.length > 10 ? 12.0 : 20.0);
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchCallback: (e, r) {
              if (onTap != null && e is FlTapUpEvent && r?.spot != null) {
                onTap!(r!.spot!.touchedBarGroupIndex);
              }
            },
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => c.ink,
              tooltipBorderRadius: BorderRadius.circular(12),
              getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                '${rod.toY.toStringAsFixed(digits)} $unit',
                Txt.text(13, weight: FontWeight.w700, color: c.onInk),
              ),
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showAxis,
                reservedSize: 32,
                getTitlesWidget: (v, m) => v == m.max
                    ? const SizedBox.shrink()
                    : Text(
                        axisLabel?.call(v) ?? v.toStringAsFixed(0),
                        style: label,
                      ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, m) => Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(labels[v.toInt()], style: label),
                ),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i],
                    color: i == selected ? Brand.amber : c.ink,
                    width: width,
                    borderRadius: BorderRadius.circular(width / 2.5),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class Sparkline extends StatelessWidget {
  const Sparkline(this.values, {super.key, this.color});
  final List<double> values;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      painter: _SparkPainter(values, color ?? context.brand.ink),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.v, this.color);
  final List<double> v;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    if (v.length < 2) return;
    final lo = v.reduce(math.min), hi = v.reduce(math.max);
    final span = (hi - lo).abs() < 1e-9 ? 1 : hi - lo;
    final path = Path();
    for (var i = 0; i < v.length; i++) {
      final x = i / (v.length - 1) * s.width,
          y = s.height - (v[i] - lo) / span * s.height;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.v != v || o.color != color;
}

/// Battery as a ring: an amber arc on a quiet track, the percentage in the middle.
class BatteryRing extends StatelessWidget {
  const BatteryRing({
    super.key,
    required this.pct,
    required this.charging,
    this.size = 96,
  });
  final int? pct;
  final bool charging;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Semantics(
      label: pct == null
          ? 'Ring battery: waiting for the ring'
          : 'Ring battery $pct%${charging ? ', charging' : ''}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _ArcPainter(
            (pct ?? 0) / 100,
            c.fill,
            Brand.amber,
            size * 0.1,
            full: true,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (charging) Icon(Icons.bolt, size: size * 0.2, color: c.ink),
                Text(
                  pct == null ? '–' : '$pct%',
                  style: Txt.display(size * 0.3, color: c.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(
    this.value,
    this.track,
    this.color,
    this.stroke, {
    this.full = false,
  });
  final double value, stroke;
  final Color track, color;
  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(stroke / 2);
    final start = full ? -math.pi / 2 : math.pi * 0.75;
    final sweep = full ? math.pi * 2 : math.pi * 1.5;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, start, sweep, false, p..color = track);
    if (value > 0) {
      canvas.drawArc(
        r,
        start,
        sweep * value.clamp(0, 1),
        false,
        p..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcPainter o) =>
      o.value != value || o.color != color || o.track != track;
}

/// Recovery gauge for the amber block: a #111 arc on a translucent track.
class ScoreGauge extends StatelessWidget {
  const ScoreGauge({super.key, required this.score, this.size = 64});
  final int? score;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _ArcPainter(
          (score ?? 0) / 100,
          Brand.black.withValues(alpha: 0.14),
          Brand.black,
          size * 0.12,
        ),
      ),
    ),
  );
}

/// Tick dial for live heart rate: ink ticks, an amber marker at the value.
class TickDial extends StatelessWidget {
  const TickDial({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.center,
    this.size = 150,
  });
  final double? value;
  final double min, max;
  final Widget center;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return SizedBox(
      width: size,
      height: size * 0.8,
      child: CustomPaint(
        painter: _TickPainter(
          value == null ? null : ((value! - min) / (max - min)).clamp(0, 1),
          c.ink,
          c.line,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: size * 0.26),
          child: Align(alignment: Alignment.topCenter, child: center),
        ),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.frac, this.on, this.off);
  final double? frac;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 41;
    final c = Offset(size.width / 2, size.width / 2);
    final rOut = size.width / 2 - 4, rIn = rOut - 12;
    for (var i = 0; i < n; i++) {
      final t = i / (n - 1);
      final a = math.pi * 0.8 + t * math.pi * 1.4;
      final lit = frac != null && t <= frac!;
      final major = i % 10 == 0;
      final p = Paint()
        ..color = lit ? on : off
        ..strokeWidth = major ? 3 : 2
        ..strokeCap = StrokeCap.round;
      final r1 = major ? rIn - 4 : rIn;
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * r1,
        c + Offset(math.cos(a), math.sin(a)) * rOut,
        p,
      );
    }
    if (frac != null) {
      final a = math.pi * 0.8 + frac! * math.pi * 1.4;
      final at = c + Offset(math.cos(a), math.sin(a)) * (rOut - 6);
      canvas.drawCircle(at, 8, Paint()..color = Brand.amber);
      canvas.drawCircle(
        at,
        8,
        Paint()
          ..color = Brand.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_TickPainter o) =>
      o.frac != frac || o.on != on || o.off != off;
}

String hm(int unix) {
  final d = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String hoursMinutes(Duration d) => '${d.inHours} h ${d.inMinutes % 60} min';

String signed(double? v, [int digits = 0]) =>
    v == null ? '' : '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(digits)}';

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Tue 9 Dec".
String dayLabel(DateTime d) =>
    '${weekdays[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';

double? average(Iterable<double> v) =>
    v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
