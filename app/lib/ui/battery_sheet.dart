import 'package:flutter/material.dart';

import '../ring/ring_controller.dart';
import 'brand.dart';
import 'charts.dart';
import 'components.dart';

/// Tap the battery ring: charge details, the battery-life estimate and the battery's own temperature.
void showBatterySheet(BuildContext context, RingController ring) {
  showBrandSheet<void>(
    context,
    title: 'Ring battery',
    builder: (context) => ListenableBuilder(
      listenable: ring,
      builder: (context, _) {
        final c = context.brand;
        final s = ring.state;
        final est = ring.batteryEstimate;
        if (s == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: c.ink,
                  ),
                ),
                const SizedBox(width: 14),
                Text('Waiting for the ring…', style: Txt.body(color: c.ink)),
              ],
            ),
          );
        }
        Widget row(String label, String value) => BrandRow(
          title: label,
          trailing: Text(value, style: Txt.rowTitle(color: c.ink)),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                BatteryRing(pct: s.batteryPct, charging: s.charging, size: 112),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(est.label, style: Txt.display(32, color: c.ink)),
                      if (est.basis.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Estimated ${est.basis}',
                          style: Txt.meta(color: c.mute),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            RowGroup(
              children: [
                row(
                  s.microamps >= 0 ? 'Charging current' : 'Current draw',
                  '${(s.microamps.abs() / 1000).toStringAsFixed(1)} mA',
                ),
                if (s.millivolts != null)
                  row(
                    'Voltage',
                    '${(s.millivolts! / 1000).toStringAsFixed(2)} V',
                  ),
                row('Battery temperature', '${s.tempC} °C'),
                if (s.cellMah != null) row('Cell capacity', '${s.cellMah} mAh'),
              ],
            ),
          ],
        );
      },
    ),
  );
}
