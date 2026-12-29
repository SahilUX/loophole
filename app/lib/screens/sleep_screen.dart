import 'package:material_ui/material_ui.dart';

import '../analysis/daily.dart';
import '../ring/ring_controller.dart';
import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import '../ui/page.dart';
import 'chart_sheet.dart';

class SleepScreen extends StatefulWidget {
  const SleepScreen({super.key, required this.ring});
  final RingController ring;

  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> {
  int? _pick; // index into nights; null = latest

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ring,
      builder: (context, _) {
        final ns = nights(widget.ring.records, days: 30);
        if (ns.isEmpty) return const _NoNights();
        final i = (_pick ?? ns.length - 1).clamp(0, ns.length - 1);
        final n = ns[i];
        final rec = recovery(ns, n);
        final b = rec.baseline;
        final s = n.sleep;
        final x0 = s.start.toDouble(), x1 = s.end.toDouble();
        String? vs(double? v, double? usual, String unit, [int digits = 0]) =>
            b.ready && v != null && usual != null
            ? '${signed(v - usual, digits)} $unit vs usual'
            : null;
        final hrPts = [
          for (final r in s.records)
            if (r.validHr != null)
              (r.timestamp.toDouble(), r.validHr!.toDouble()),
        ];
        final hrvPts = [
          for (final r in s.records)
            if (r.validHrv != null)
              (r.timestamp.toDouble(), r.validHrv!.toDouble()),
        ];
        String clock(double v) => hm(v.round());
        final shown = ns.length > 14 ? ns.sublist(ns.length - 14) : ns;
        final offset = ns.length - shown.length;

        Widget overnight(
          String title,
          String unit,
          List<(double, double)> pts,
          double? usual,
        ) => _ChartBlock(
          title: title,
          meta: unit,
          onOpen: () => showChartSheet(
            context,
            title: title,
            unit: unit,
            points: pts,
            minX: x0,
            maxX: x1,
            xLabel: clock,
            baseline: b.ready ? usual : null,
            gap: 20 * 60,
            note: b.ready
                ? 'The dashed line is your usual value from earlier nights.'
                : null,
          ),
          child: TimeLineChart(
            points: pts,
            minX: x0,
            maxX: x1,
            unit: unit,
            xLabel: clock,
            baseline: b.ready ? usual : null,
          ),
        );

        return BrandPage(
          title: 'Sleep',
          maxWidth: 1040,
          children: [
            if (widget.ring.sampleMode) ...[
              const StatusChip('Sample data'),
              const SizedBox(height: 12),
            ],
            DateStepper(
              label: dayLabel(n.day),
              backLabel: 'Night before',
              nextLabel: 'Night after',
              onBack: i > 0 ? () => setState(() => _pick = i - 1) : null,
              onNext: i < ns.length - 1
                  ? () => setState(() => _pick = i + 1)
                  : null,
            ),
            const SizedBox(height: 12),
            Columns(
              left: [
                HeroBlock(
                  label:
                      'Time asleep ${hoursMinutes(s.duration)}, ${hm(s.start)} to ${hm(s.end)}, estimate',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hoursMinutes(s.duration),
                        style: Txt.display(64, color: Brand.onAccent),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Time asleep',
                        style: Txt.text(
                          18,
                          weight: FontWeight.w800,
                          color: Brand.onAccent,
                        ),
                      ),
                      Text(
                        '${hm(s.start)} to ${hm(s.end)} · estimate',
                        style: Txt.body(color: Brand.onAccent),
                      ),
                      const SizedBox(height: 18),
                      _Timeline(night: n),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            hm(s.start),
                            style: Txt.meta(color: Brand.onAccent),
                          ),
                          const Spacer(),
                          Text(
                            'Dark marks: restless',
                            style: Txt.meta(color: Brand.onAccent),
                          ),
                          const Spacer(),
                          Text(
                            hm(s.end),
                            style: Txt.meta(color: Brand.onAccent),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _StatGrid(
                  stats: [
                    Stat(
                      '${n.lowestHr ?? '–'}',
                      'Lowest heart rate',
                      unit: 'bpm',
                      note: vs(n.lowestHr?.toDouble(), b.lowestHr, 'bpm'),
                    ),
                    Stat(
                      n.hrv == null ? '–' : '${n.hrv!.round()}',
                      'HRV',
                      unit: 'ms',
                      note: vs(n.hrv, b.hrv, 'ms'),
                    ),
                    Stat(
                      n.skinTemp == null ? '–' : n.skinTemp!.toStringAsFixed(1),
                      'Skin temperature',
                      unit: '°C',
                      note: vs(n.skinTemp, b.skinTemp, '°C', 1),
                    ),
                    Stat(
                      '${(n.restlessness * 100).round()}',
                      'Restless',
                      unit: '%',
                    ),
                  ],
                ),
              ],
              right: [
                overnight('Heart rate overnight', 'bpm', hrPts, b.lowestHr),
                overnight('HRV overnight', 'ms', hrvPts, b.hrv),
                _ChartBlock(
                  title: 'Recent nights',
                  meta: 'tap a night',
                  child: Bars(
                    values: [
                      for (final x in shown) x.sleep.duration.inMinutes / 60,
                    ],
                    labels: [
                      for (final x in shown)
                        weekdays[x.day.weekday - 1].substring(0, 1),
                    ],
                    selected: i - offset,
                    unit: 'h',
                    digits: 1,
                    showAxis: true,
                    axisLabel: (v) => '${v.round()}h',
                    onTap: (j) => setState(() => _pick = offset + j),
                  ),
                ),
                const SizedBox(height: 16),
                RowGroup(
                  children: [
                    ListRow(
                      leading: Icons.list,
                      title: 'All nights',
                      subtitle: ns.length == 1
                          ? '1 night in the last 30 days'
                          : '${ns.length} nights in the last 30 days',
                      chevron: true,
                      onTap: () => _openNights(
                        context,
                        ns,
                        (j) => setState(() => _pick = j),
                        sample: widget.ring.sampleMode,
                      ),
                    ),
                    ListRow(
                      leading: Icons.info_outline,
                      title: 'How sleep is estimated',
                      subtitle: 'An estimate, with no sleep stages',
                      chevron: true,
                      onTap: () => _showHow(context),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// A chart with its heading; the heading row opens the chart's drawer.
class _ChartBlock extends StatelessWidget {
  const _ChartBlock({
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
            child: PressFill(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title, style: Txt.rowTitle(color: c.ink)),
                    ),
                    if (meta != null)
                      Text(meta!, style: Txt.meta(color: c.mute)),
                    if (onOpen != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: c.mute,
                        ),
                      ),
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

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.stats});
  final List<Widget> stats;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < stats.length; r += 2) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: stats[r]),
              const SizedBox(width: 16),
              Expanded(child: stats[r + 1]),
            ],
          ),
        ),
      ],
    ],
  );
}

/// Still vs restless across the night: a #111 track with marks where the ring saw movement.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.night});
  final Night night;

  @override
  Widget build(BuildContext context) {
    final s = night.sleep;
    final span = (s.end - s.start).clamp(1, 1 << 31);
    return ExcludeSemantics(
      child: SizedBox(
        height: 24,
        child: LayoutBuilder(
          builder: (context, c) => ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                Container(color: Brand.black.withValues(alpha: 0.16)),
                for (final r in s.records)
                  if (r.motion > 5 || r.steps > 0)
                    Positioned(
                      left: (r.timestamp - s.start) / span * c.maxWidth,
                      top: 0,
                      bottom: 0,
                      width: (6 * 60 / span * c.maxWidth).clamp(3, c.maxWidth),
                      child: Container(color: Brand.black),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoNights extends StatelessWidget {
  const _NoNights();

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    const steps = [
      'Charge the ring before bed.',
      'Wear it snugly on your finger.',
      'Keep the ring near your phone when you want to sync.',
      'Open the app in the morning to sync your night.',
    ];
    return BrandPage(
      title: 'Sleep',
      maxWidth: 560,
      children: [
        const EmptyState(
          icon: Icons.bedtime_outlined,
          title: 'No nights yet',
          message: 'Loophole estimates sleep from a night of readings. To get your first:',
        ),
        for (final (i, t) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 36,
                  child: Text('${i + 1}', style: Txt.sheetTitle(color: c.ink)),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(t, style: Txt.body(color: c.ink)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Every night in the last 30 days, newest first, as its own page. Tapping one shows it on Sleep.
void _openNights(
  BuildContext context,
  List<Night> ns,
  ValueChanged<int> onPick, {
  required bool sample,
}) => pushPage<void>(
  context,
  title: 'All nights',
  builder: (context) => BrandPage(
    title: 'All nights',
    children: [
      if (sample) ...[
        const StatusChip('Sample data'),
        const SizedBox(height: 12),
      ],
      RowGroup(
        children: [
          for (var j = ns.length - 1; j >= 0; j--)
            ListRow(
              title: dayLabel(ns[j].day),
              subtitle:
                  '${hm(ns[j].sleep.start)} to ${hm(ns[j].sleep.end)} · lowest heart rate ${ns[j].lowestHr ?? '–'} bpm',
              value: hoursMinutes(ns[j].sleep.duration),
              chevron: true,
              onTap: () {
                onPick(j);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    ],
  ),
);

void _showHow(BuildContext context) => showBrandSheet<void>(
  context,
  title: 'How sleep is estimated',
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
          'Loophole looks at the night window, 18:00 the evening before to 14:00, and finds the longest stretch '
          'where the ring had a heart rate and you barely moved. Short gaps of up to 20 minutes are allowed.',
        ),
        p(
          'That stretch is the sleep estimate. Records with movement inside it are shown as restless. There are '
          'no sleep stages.',
        ),
        p(
          'It is Loophole\'s own method, not Ultrahuman\'s, and it hasn\'t been checked against a real night. '
          '"Usual" is the median of up to 14 earlier nights, shown as a dashed line on the charts.',
        ),
      ],
    );
  },
);
