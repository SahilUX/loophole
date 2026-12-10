import 'dart:io';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../ring/protocol.dart';
import '../ring/ring_controller.dart';
import '../ui/appearance.dart';
import '../ui/battery_sheet.dart';
import '../ui/brand.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import 'about_sheet.dart';
import 'today_screen.dart' show LinkChip;

/// The Ring tab is Loophole's one settings page: the ring, its modes, sharing, appearance and About.
class RingScreen extends StatelessWidget {
  const RingScreen({super.key, required this.ring, required this.appearance});
  final RingController ring;
  final Appearance appearance;

  static const _modes = {
    BatteryMode.turbo: 'Chill and Critical both off.',
    BatteryMode.chill: 'Chill on, Critical off.',
    BatteryMode.critical: 'Critical on. The ring may refuse live heart rate.',
  };

  Future<void> _export(BuildContext context) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/loophole-export.csv');
    final b = StringBuffer(
      'time_utc,index,hr,rmssd_ms,spo2,pulse_confidence,skin_temp_c,second_temp_c,motion,steps,byte_28,byte_29\n',
    );
    for (final r in ring.records) {
      b.writeln(
        [
          DateTime.fromMillisecondsSinceEpoch(
            r.timestamp * 1000,
            isUtc: true,
          ).toIso8601String(),
          r.index,
          r.hr,
          r.rmssdMs,
          r.spo2,
          r.pulseConfidence,
          r.skinTempC ?? '',
          r.secondTempC ?? '',
          r.motion,
          r.steps,
          r.byte28,
          r.byte29,
        ].join(','),
      );
    }
    await f.writeAsString(b.toString());
    await SharePlus.instance.share(
      ShareParams(files: [XFile(f.path)], subject: 'Loophole data'),
    );
  }

  Future<void> _forget(BuildContext context) async {
    final c = context.brand;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forget this ring?'),
        content: const Text(
          'Loophole stops connecting to it. Readings already stored in the app are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: c.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Forget'),
          ),
        ],
      ),
    );
    if (ok == true) await ring.forget();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ring, appearance]),
      builder: (context, _) {
        final c = context.brand;
        final s = ring.state;
        final connected = ring.connected;
        final id = ring.identity;
        final details = [
          if (id?.finishCode != null) 'Finish ${id!.finishCode}',
          if (id?.size != null) 'Size ${id!.size}',
          if (ring.firmware != null) 'Firmware ${ring.firmware}',
        ];
        final current =
            appearance.value ?? MediaQuery.platformBrightnessOf(context);

        final top = [
          Semantics(
            button: true,
            label: 'Ring battery details',
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => showBatterySheet(context, ring),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    BatteryRing(
                      pct: s?.batteryPct,
                      charging: s?.charging ?? false,
                      size: 132,
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s == null
                                ? 'Waiting for the ring'
                                : ring.batteryEstimate.label,
                            style: Txt.display(30, color: c.ink),
                          ),
                          const SizedBox(height: 10),
                          LinkChip(link: ring.link),
                          const SizedBox(height: 10),
                          Text(
                            details.isEmpty
                                ? 'No details yet'
                                : details.join(' · '),
                            style: Txt.meta(color: c.mute),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SectionHeading('Battery mode'),
          Segmented<BatteryMode>(
            values: BatteryMode.values,
            labels: const ['Turbo', 'Chill', 'Critical'],
            selected: ring.mode,
            expand: true,
            onChanged: connected ? ring.setMode : null,
          ),
          const SizedBox(height: 10),
          Text(
            ring.mode == null
                ? 'Shown once the ring reports its mode.'
                : _modes[ring.mode]!,
            style: Txt.meta(color: c.mute),
          ),
          const SectionHeading('Sensors and sharing'),
          RowGroup(
            children: [
              BrandRow(
                title: 'Blood oxygen (SpO2)',
                subtitle: 'Sends the command Gadgetbridge uses for SpO2 sensing. Untested here.',
                trailing: Switch(
                  value: ring.spo2On ?? false,
                  onChanged: connected && ring.spo2On != null
                      ? ring.setSpo2
                      : null,
                ),
              ),
              // Apple Health needs an entitlement this project doesn't have yet.
              if (Platform.isAndroid)
                BrandRow(
                  title: 'Health Connect',
                  subtitle: ring.healthStatus ?? 'Writes heart rate, HRV, SpO2, steps and sleep, for other apps to use. Untested.',
                  trailing: Switch(
                    value: ring.healthOn,
                    onChanged: ring.setHealth,
                  ),
                ),
              if (Platform.isAndroid)
                BrandRow(
                  title: 'Run in the background',
                  subtitle: ring.backgroundAllowed == true
                      ? 'Allowed by Android. Syncing overnight is untested.'
                      : 'Ask Android to let Loophole run with the screen off. Untested overnight.',
                  trailing: Switch(
                    value: ring.backgroundAllowed ?? false,
                    onChanged: ring.backgroundAllowed == true
                        ? null
                        : (_) => ring.allowBackground(),
                  ),
                ),
            ],
          ),
        ];

        final bottom = [
          SectionHeading(
            'Appearance',
            trailing: Segmented<Brightness>(
              values: const [Brightness.light, Brightness.dark],
              labels: const ['Light', 'Dark'],
              selected: current,
              onChanged: appearance.set,
            ),
          ),
          const SizedBox(height: 8),
          RowGroup(
            children: [
              BrandRow(
                leading: Icons.history,
                title: 'Ring activity',
                subtitle: 'What the ring logged: restarts, charging, modes',
                chevron: true,
                enabled: connected,
                onTap: () => showActivitySheet(context, ring),
              ),
              BrandRow(
                leading: Icons.ios_share,
                title: 'Export my data',
                subtitle: ring.records.isEmpty
                    ? 'No readings yet'
                    : '${ring.records.length} readings as a CSV file',
                enabled: ring.records.isNotEmpty,
                onTap: () => _export(context),
              ),
              if (Platform.isAndroid)
                BrandRow(
                  leading: Icons.widgets_outlined,
                  title: 'Add the home screen widget',
                  onTap: () async {
                    await ring.updateWidget(force: true);
                    await HomeWidget.requestPinWidget(
                      androidName: 'RingWidgetProvider',
                    );
                  },
                ),
              BrandRow(
                leading: Icons.info_outline,
                title: 'About Loophole',
                subtitle: 'Version, privacy, feedback, licences',
                chevron: true,
                onTap: () => showAboutSheet(context),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'Loophole talks to your ring directly over Bluetooth. No account and no server. Your readings stay in '
            'this app\'s storage unless you export them or turn on sharing above.',
            style: Txt.meta(color: c.mute),
          ),
          const SizedBox(height: 40),
          DangerButton('Forget this ring', onPressed: () => _forget(context)),
        ];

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
                    const ScreenTitle('Ring'),
                    Columns(left: top, right: bottom),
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

/// The ring's own activity log as a drawer: one roomy row per event, Simple or All.
void showActivitySheet(BuildContext context, RingController ring) {
  ring.loadEvents();
  final all = ValueNotifier(false);
  showBrandSheet<void>(
    context,
    title: 'Ring activity',
    tall: true,
    builder: (context) => ListenableBuilder(
      listenable: Listenable.merge([ring, all]),
      builder: (context, _) {
        final c = context.brand;
        final evs = ring.events
            .where(
              (e) =>
                  e.code != null &&
                  e.valid &&
                  (all.value || friendlyEvent(e.code) != null),
            )
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'What most of these mean hasn\'t been checked.',
                    style: Txt.meta(color: c.mute),
                  ),
                ),
                const SizedBox(width: 12),
                Segmented<bool>(
                  values: const [false, true],
                  labels: const ['Simple', 'All'],
                  selected: all.value,
                  onChanged: (v) => all.value = v,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (ring.events.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator(color: c.ink)),
              )
            else
              RowGroup(
                children: [
                  for (final e in evs)
                    BrandRow(
                      title: friendlyEvent(e.code) ?? eventName(e.code),
                      subtitle: all.value && friendlyEvent(e.code) != null
                          ? eventName(e.code)
                          : null,
                      trailing: Text(
                        _when(e.time),
                        style: Txt.meta(color: c.mute),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    ),
  ).whenComplete(all.dispose);
}

String _when(int unix) {
  final d = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
  return '${d.day} ${months[d.month - 1]}, ${hm(unix)}';
}
