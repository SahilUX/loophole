import 'dart:io';

import 'package:material_ui/material_ui.dart';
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
import '../ui/haptics.dart';
import '../ui/page.dart';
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

  static const _sampleOff = 'Off with sample data';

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
    final ok = await showConfirmDialog(
      context,
      title: 'Forget this ring?',
      message: 'Loophole stops connecting to it. Readings already stored in the app are kept.',
      confirm: 'Forget',
      icon: Icons.link_off,
    );
    if (!ok) return;
    Haptics.warning();
    await ring.forget();
  }

  Future<void> _setMode(BatteryMode mode) async {
    if (await ring.setMode(mode) == false) Haptics.error();
  }

  Future<void> _setSpo2(bool on) async {
    if (await ring.setSpo2(on) == false) Haptics.error();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ring, appearance]),
      builder: (context, _) {
        final c = context.brand;
        final s = ring.state;
        final connected = ring.connected;
        final sample = ring.sampleMode;
        final id = ring.identity;
        final details = [
          if (id?.finishCode != null) 'Finish ${id!.finishCode}',
          if (id?.size != null) 'Size ${id!.size}',
          if (ring.firmware != null) 'Firmware ${ring.firmware}',
        ];
        final current =
            appearance.value ?? MediaQuery.platformBrightnessOf(context);

        final top = [
          PressFill(
            label: s == null
                ? 'Ring battery details'
                : 'Ring battery details: ${s.batteryPct}%, ${ring.batteryEstimate.label}, ${ring.link.name}${sample ? ', sample data' : ''}',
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
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          children: [
                            LinkChip(link: ring.link),
                            if (sample) const StatusChip('Sample data'),
                          ],
                        ),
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
          if (connected && ring.message != null) ...[
            const SizedBox(height: 16),
            ErrorBox(ring.message!),
          ],
          const SectionHeading('Battery mode'),
          Segmented<BatteryMode>(
            values: BatteryMode.values,
            labels: const ['Turbo', 'Chill', 'Critical'],
            selected: ring.mode,
            expand: true,
            onChanged: connected ? _setMode : null,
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
              SwitchRow(
                title: 'Blood oxygen (SpO2)',
                subtitle: 'Sends the command Gadgetbridge uses for SpO2 sensing. Untested here.',
                value: ring.spo2On ?? false,
                onChanged: connected && ring.spo2On != null ? _setSpo2 : null,
              ),
              // Apple Health needs an entitlement this project doesn't have yet.
              if (Platform.isAndroid)
                SwitchRow(
                  title: 'Health Connect',
                  subtitle: sample ? _sampleOff : ring.healthStatus ?? 'Writes heart rate, HRV, SpO2, steps and sleep, for other apps to use. Untested.',
                  value: !sample && ring.healthOn,
                  onChanged: sample ? null : ring.setHealth,
                ),
              if (Platform.isAndroid)
                SwitchRow(
                  title: 'Run in the background',
                  subtitle: sample
                      ? _sampleOff
                      : ring.backgroundAllowed == true
                      ? 'Allowed by Android. Syncing overnight is untested.'
                      : 'Ask Android to let Loophole run with the screen off. Untested overnight.',
                  value: !sample && (ring.backgroundAllowed ?? false),
                  onChanged: sample || ring.backgroundAllowed == true
                      ? null
                      : (_) => ring.allowBackground(),
                ),
            ],
          ),
        ];

        final bottom = [
          const SectionHeading('Appearance'),
          Segmented<Brightness>(
            values: const [Brightness.light, Brightness.dark],
            labels: const ['Light', 'Dark'],
            selected: current,
            onChanged: appearance.set,
          ),
          const SectionHeading('More'),
          RowGroup(
            children: [
              ListRow(
                leading: Icons.history,
                title: 'Ring activity',
                subtitle: 'What the ring logged: restarts, charging, modes',
                chevron: true,
                enabled: connected,
                onTap: () => pushPage<void>(
                  context,
                  title: 'Ring activity',
                  builder: (_) => ActivityScreen(ring: ring),
                ),
              ),
              ListRow(
                leading: Icons.ios_share,
                title: 'Export my data',
                subtitle: sample
                    ? _sampleOff
                    : ring.records.isEmpty
                    ? 'No readings yet'
                    : '${ring.records.length} readings as a CSV file',
                enabled: !sample && ring.records.isNotEmpty,
                onTap: () => _export(context),
              ),
              if (Platform.isAndroid)
                ListRow(
                  leading: Icons.widgets_outlined,
                  title: 'Add the home screen widget',
                  enabled: !sample,
                  onTap: () async {
                    await ring.updateWidget(force: true);
                    await HomeWidget.requestPinWidget(
                      androidName: 'RingWidgetProvider',
                    );
                  },
                ),
              ListRow(
                leading: Icons.info_outline,
                title: 'About Loophole',
                subtitle: 'Version, privacy, feedback, licences',
                chevron: true,
                onTap: () => pushPage<void>(
                  context,
                  title: 'About',
                  builder: (_) => const AboutScreen(),
                ),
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
          if (sample)
            PrimaryButton(
              'Leave sample data',
              icon: Icons.logout,
              onPressed: ring.leaveDemo,
            )
          else
            DestructiveButton(
              'Forget this ring',
              icon: Icons.link_off,
              onPressed: () => _forget(context),
            ),
        ];

        return BrandPage(
          title: 'Ring',
          maxWidth: 1040,
          children: [Columns(left: top, right: bottom)],
        );
      },
    );
  }
}

/// The ring's own activity log as its own page: one roomy row per event, Simple or All.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.ring});
  final RingController ring;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  bool _all = false;
  bool _asked = false; // the log is asked for after the first frame

  @override
  void initState() {
    super.initState();
    // After the first frame: loading notifies listeners, which can't happen mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _asked = true;
      widget.ring.loadEvents();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ring = widget.ring;
    return ListenableBuilder(
      listenable: ring,
      builder: (context, _) {
        final c = context.brand;
        final evs = ring.events
            .where(
              (e) =>
                  e.code != null &&
                  e.valid &&
                  (_all || friendlyEvent(e.code) != null),
            )
            .toList();
        final loading = ring.eventsLoading || !_asked;
        return BrandPage(
          title: 'Ring activity',
          children: [
            Segmented<bool>(
              values: const [false, true],
              labels: const ['Simple', 'All'],
              selected: _all,
              onChanged: (v) => setState(() => _all = v),
            ),
            const SizedBox(height: 10),
            Text(
              'What most of these mean hasn\'t been checked.',
              style: Txt.meta(color: c.mute),
            ),
            const SizedBox(height: 12),
            if (ring.eventsError != null && !loading) ...[
              ErrorBox(ring.eventsError!, onRetry: ring.loadEvents),
              const SizedBox(height: 16),
            ],
            if (ring.events.isEmpty) ...[
              if (loading)
                const LoadingRows(count: 4, label: 'Reading the ring\'s log')
              else if (ring.eventsError == null)
                const EmptyState(
                  icon: Icons.history,
                  title: 'Nothing to show',
                  message: 'The ring\'s log is empty.',
                ),
            ] else if (evs.isEmpty)
              const EmptyState(
                icon: Icons.history,
                title: 'Nothing to show',
                message: 'The ring logged nothing Loophole can name. Choose All to see every entry.',
              )
            else
              RowGroup(
                children: [
                  for (final e in evs)
                    ListRow(
                      title: friendlyEvent(e.code) ?? eventName(e.code),
                      subtitle: _all && friendlyEvent(e.code) != null
                          ? eventName(e.code)
                          : null,
                      value: _when(e.time),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

String _when(int unix) {
  final d = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
  return '${d.day} ${months[d.month - 1]}, ${hm(unix)}';
}
