import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ring/ring_controller.dart';
import '../ui/brand.dart';
import '../ui/components.dart';
import '../ui/haptics.dart';
import '../ui/page.dart';

/// Paced breathing (5.5 breaths/min: 5.5 s in, 5.5 s out) while the ring streams heart rate in breathing mode.
/// Its own page, with Start or End session pinned at the bottom.
class BreatheScreen extends StatefulWidget {
  const BreatheScreen({super.key, required this.ring});
  final RingController ring;

  @override
  State<BreatheScreen> createState() => _BreatheScreenState();
}

class _BreatheScreenState extends State<BreatheScreen> {
  final _key = GlobalKey<_BreatheState>();

  @override
  Widget build(BuildContext context) {
    final ring = widget.ring;
    return ListenableBuilder(
      listenable: ring,
      builder: (context, _) => BrandPage(
        title: 'Breathwork',
        pinnedDetail: ring.connected || ring.breathRunning
            ? null
            : 'Connect your ring to start.',
        pinned: [
          ring.breathRunning
              ? PrimaryButton(
                  'End session',
                  icon: Icons.stop,
                  onPressed: () {
                    Haptics.commit();
                    _key.currentState?.finish();
                  },
                )
              : PrimaryButton(
                  'Start',
                  icon: Icons.play_arrow,
                  onPressed: ring.connected
                      ? () {
                          if (ring.breathStarting || ring.liveStarting) return;
                          Haptics.commit();
                          _key.currentState?.start();
                        }
                      : null,
                ),
        ],
        children: [_Breathe(key: _key, ring: ring)],
      ),
    );
  }
}

class _Breathe extends StatefulWidget {
  const _Breathe({super.key, required this.ring});
  final RingController ring;

  @override
  State<_Breathe> createState() => _BreatheState();
}

class _BreatheState extends State<_Breathe>
    with SingleTickerProviderStateMixin {
  static const _cycle = Duration(milliseconds: 11000);
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: _cycle,
  );
  Duration _length = const Duration(minutes: 3);
  DateTime? _started;
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    _anim.dispose();
    if (widget.ring.breathRunning) widget.ring.stopBreath();
    super.dispose();
  }

  Future<void> start() async {
    if (await widget.ring.startBreath(_length) == false) Haptics.error();
    if (!widget.ring.breathRunning || !mounted) return;
    _started = DateTime.now();
    _anim.repeat();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!widget.ring.breathRunning) finish();
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  void finish() {
    _tick?.cancel();
    _anim.stop();
    widget.ring.stopBreath();
    if (mounted) setState(() => _started = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: widget.ring,
      builder: (context, _) {
        final ring = widget.ring;
        final running = ring.breathRunning && _started != null;
        final hrs = ring.breathHr;
        final left = running
            ? _length - DateTime.now().difference(_started!)
            : _length;
        final first = hrs.isEmpty
            ? null
            : hrs.take(10).map((e) => e.$2).reduce((a, b) => a + b) /
                  math.min(10, hrs.length);
        final lastAvg = hrs.length < 20
            ? null
            : hrs
                      .skip(hrs.length - 10)
                      .map((e) => e.$2)
                      .reduce((a, b) => a + b) /
                  10;
        return Column(
          children: [
            if (ring.connected && ring.message != null) ...[
              ErrorBox(ring.message!),
              const SizedBox(height: 16),
            ],
            const SizedBox(height: 12),
            SizedBox(
              height: 300,
              child: Center(
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) {
                    // Under Reduce Motion the circle stays still and only the words change.
                    final v = running && !reduce
                        ? math.sin(_anim.value * 2 * math.pi - math.pi / 2) *
                                  0.5 +
                              0.5
                        : 0.45;
                    final inhale = _anim.value < 0.5;
                    final d = 140 + 140 * v;
                    return Semantics(
                      liveRegion: true,
                      label: running
                          ? (inhale ? 'Breathe in' : 'Breathe out')
                          : 'Ready',
                      child: Container(
                        width: d,
                        height: d,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Brand.amber,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          ring.breath != null && running
                              ? '${ring.breath!.hr}'
                              : '',
                          style: Txt.display(56, color: Brand.onAccent),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              running
                  ? (_anim.value < 0.5 ? 'Breathe in' : 'Breathe out')
                  : 'Ready when you are',
              style: Txt.display(34, color: c.ink),
            ),
            const SizedBox(height: 8),
            if (running)
              Text(
                '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')} left'
                '${first != null && lastAvg != null ? ' · heart rate ${first.round()} → ${lastAvg.round()} bpm' : ''}',
                style: Txt.body(color: c.mute),
              )
            else ...[
              Text(
                'Keep the ring on and your hand still.',
                style: Txt.body(color: c.mute),
              ),
              const SizedBox(height: 24),
              Segmented<int>(
                values: const [1, 3, 5],
                labels: const ['1 min', '3 min', '5 min'],
                selected: _length.inMinutes,
                onChanged: (m) =>
                    setState(() => _length = Duration(minutes: m)),
              ),
              if (hrs.length >= 20 && first != null && lastAvg != null) ...[
                const SizedBox(height: 20),
                Text(
                  'Last session: heart rate ${first.round()} → ${lastAvg.round()} bpm',
                  style: Txt.meta(color: c.mute),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}
