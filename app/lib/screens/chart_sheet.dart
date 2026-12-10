import 'package:flutter/material.dart';

import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';

/// One drawer for every chart: a bigger chart you can touch to read, the lowest, average and highest, and the
/// values as a list when there are few enough to read (days, not minutes).
void showChartSheet(
  BuildContext context, {
  required String title,
  required String unit,
  required List<(double, double)> points,
  required double minX,
  required double maxX,
  required String Function(double x) xLabel,
  double? baseline,
  double gap = 1.5,
  int digits = 0,
  String? note,
}) {
  showBrandSheet<void>(
    context,
    title: title,
    tall: true,
    builder: (context) {
      final c = context.brand;
      final ys = points.map((p) => p.$2).toList();
      String f(double v) => v.toStringAsFixed(digits);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ys.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: Stat(
                    f(ys.reduce((a, b) => a < b ? a : b)),
                    'Lowest',
                    unit: unit,
                    size: 30,
                  ),
                ),
                Expanded(
                  child: Stat(f(average(ys)!), 'Average', unit: unit, size: 30),
                ),
                Expanded(
                  child: Stat(
                    f(ys.reduce((a, b) => a > b ? a : b)),
                    'Highest',
                    unit: unit,
                    size: 30,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 24),
          TimeLineChart(
            points: points,
            minX: minX,
            maxX: maxX,
            height: 260,
            digits: digits,
            unit: unit,
            xLabel: xLabel,
            baseline: baseline,
            gap: gap,
          ),
          const SizedBox(height: 10),
          Text(
            'Touch the chart to read a value.',
            style: Txt.meta(color: c.mute),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note, style: Txt.meta(color: c.mute)),
          ],
          if (points.isNotEmpty && points.length <= 31) ...[
            const SizedBox(height: 24),
            RowGroup(
              children: [
                for (final p in points.reversed)
                  BrandRow(
                    title: xLabel(p.$1),
                    trailing: Text(
                      '${f(p.$2)} $unit',
                      style: Txt.rowTitle(color: c.ink),
                    ),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );
}
