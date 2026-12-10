import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../demo.dart';
import '../ring/ring_client.dart';
import '../ring/ring_controller.dart';
import '../ui/brand.dart';
import '../ui/components.dart';

/// "Ring ending 4F2A": the last four characters only, so the full Bluetooth name (which holds the hardware
/// address) is never on screen.
String ringSuffix(String name) =>
    'Ring ending ${name.length <= 4 ? name : name.substring(name.length - 4)}';

class PairScreen extends StatefulWidget {
  const PairScreen({super.key, required this.ring});
  final RingController ring;

  @override
  State<PairScreen> createState() => _PairScreenState();
}

enum _Problem { none, denied, failed }

class _PairScreenState extends State<PairScreen> {
  bool _demoAllowed = false; // demo mode: "Allow Bluetooth" was tapped
  final Map<String, FoundRing> _found = {};
  StreamSubscription<FoundRing>? _scan;
  Timer? _patience;
  _Problem _problem = _Problem.none;
  String? _error;
  String? _picked;
  bool _waitedLong = false, _connecting = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await _scan?.cancel();
    _patience?.cancel();
    setState(() {
      _found.clear();
      _picked = null;
      _error = null;
      _problem = _Problem.none;
      _waitedLong = false;
    });
    final denied = kDemo
        ? kDemoScene == 'pair-denied' && !_demoAllowed
        : !await RingController.ensurePermissions();
    if (denied) {
      setState(() => _problem = _Problem.denied);
      return;
    }
    // After about 20 seconds with no ring, the tips become a short list.
    _patience = Timer(const Duration(seconds: 20), () {
      if (mounted) setState(() => _waitedLong = true);
    });
    final stream = kDemo && kDemoScene == 'pair-none'
        ? const Stream<FoundRing>.empty()
        : kDemo
        ? Stream.periodic(
            const Duration(milliseconds: 700),
            (i) => FoundRing(
              'demo$i',
              demoRingNames[i % demoRingNames.length],
              i.isEven ? -58 : -77,
            ),
          ).take(2)
        : scanRings();
    _scan = stream.listen(
      (r) => setState(() {
        _found[r.id] = r;
        if (_found.length == 1) _picked ??= r.id;
      }),
      onError: (Object e) => setState(() {
        _problem = _Problem.failed;
        _error = 'Scan failed (${errorKind(e)}).';
      }),
    );
  }

  Future<void> _use() async {
    final r = _found[_picked];
    if (r == null) return;
    setState(() => _connecting = true);
    await _scan?.cancel();
    if (kDemo) {
      await Future<void>.delayed(const Duration(seconds: 1));
      seedDemo(widget.ring, scene: 'full');
      return;
    }
    await widget.ring.choose(r);
  }

  @override
  void dispose() {
    _scan?.cancel();
    _patience?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final rings = _found.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    final denied = _problem == _Problem.denied;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Readable(
          max: 560,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(gutter, 24, gutter, 24),
            children: [
              const RingGlyph(size: 56),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(
                  denied ? 'Allow Bluetooth' : 'Find your ring',
                  style: Txt.title(color: c.ink),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                denied
                    ? 'Bluetooth permission is needed to find your ring. Loophole uses it only to talk to the ring.'
                    : 'Your ring, your data. No account and no server: Loophole talks to your ring over Bluetooth and '
                          'keeps readings in this app.',
                style: Txt.body(color: c.ink),
              ),
              const SizedBox(height: 28),
              if (_problem == _Problem.failed && _error != null) ...[
                AlertBlock(_error!),
                const SizedBox(height: 20),
              ],
              if (!denied && rings.isNotEmpty) ...[
                Text(
                  rings.length == 1 ? 'Ring nearby' : 'Rings nearby',
                  style: Txt.section(color: c.ink),
                ),
                const SizedBox(height: 4),
                RowGroup(
                  children: [
                    for (final r in rings)
                      _RingRow(
                        ring: r,
                        picked: r.id == _picked,
                        onTap: _connecting
                            ? null
                            : () => setState(() => _picked = r.id),
                      ),
                  ],
                ),
                const SizedBox(height: 28),
              ],
              if (!denied && rings.isEmpty && !_waitedLong)
                Row(
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Looking for rings nearby…',
                      style: Txt.rowTitle(color: c.ink),
                    ),
                  ],
                ),
              if (!denied && rings.isEmpty && _waitedLong) ...[
                Text('No ring found yet', style: Txt.section(color: c.ink)),
                const SizedBox(height: 6),
                const HandUnderline(),
              ],
              if (!denied) ...[
                const SizedBox(height: 20),
                _Tips(numbered: _waitedLong && rings.isEmpty),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: Readable(
        max: 560,
        child: PinnedBar(
          children: [
            if (denied)
              PrimaryButton(
                'Allow Bluetooth',
                onPressed: () async {
                  if (kDemo) {
                    // Demo: pretend permission was granted; never ask the system.
                    _demoAllowed = true;
                    await _start();
                    return;
                  }
                  if (!await RingController.ensurePermissions()) {
                    await openAppSettings();
                  }
                  await _start();
                },
              )
            else
              PrimaryButton(
                'Use this ring',
                busy: _connecting,
                onPressed: _picked == null ? null : _use,
              ),
            const SizedBox(height: 4),
            QuietButton(
              'Scan again',
              icon: Icons.refresh,
              onPressed: _connecting ? null : _start,
            ),
          ],
        ),
      ),
    );
  }
}

class _RingRow extends StatelessWidget {
  const _RingRow({required this.ring, required this.picked, this.onTap});
  final FoundRing ring;
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final signal = ring.rssi > -65
        ? 'Strong signal'
        : ring.rssi > -80
        ? 'Good signal'
        : 'Weak signal';
    return Semantics(
      selected: picked,
      inMutuallyExclusiveGroup: true,
      child: BrandRow(
        title: ringSuffix(ring.name),
        subtitle: signal,
        onTap: onTap,
        trailing: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: picked ? Brand.amber : Colors.transparent,
            border: Border.all(color: picked ? Brand.amber : c.mute, width: 2),
          ),
          child: picked
              ? const Icon(Icons.check, size: 18, color: Brand.onAccent)
              : null,
        ),
      ),
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips({required this.numbered});
  final bool numbered;

  static const _tips = [
    'Keep the ring close to your phone.',
    'Close the Ultrahuman app first: a ring connected to another app may not show up.',
    'If it still doesn\'t show, put the ring on its charger.',
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    if (!numbered) {
      return Text(
        'Not showing up? ${_tips.join(' ')}',
        style: Txt.meta(color: c.mute),
      );
    }
    return Column(
      children: [
        for (final (i, t) in _tips.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 32,
                  child: Text('${i + 1}', style: Txt.display(24, color: c.ink)),
                ),
                Expanded(
                  child: Text(t, style: Txt.body(color: c.ink)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
