import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../demo.dart';
import '../ring/ring_client.dart';
import '../ring/ring_controller.dart';
import '../ui/brand.dart';
import '../ui/components.dart';
import '../ui/haptics.dart';
import '../ui/page.dart';

/// "Ring ending 4F2A": the last four characters only, so the full Bluetooth name (which holds the hardware
/// address) is never on screen.
String ringSuffix(String name) =>
    'Ring ending ${name.length <= 4 ? name : name.substring(name.length - 4)}';

class PairScreen extends StatefulWidget {
  /// Tests pass their own [ensurePermissions] and [scan]: no system prompt, no Bluetooth.
  const PairScreen({
    super.key,
    required this.ring,
    this.ensurePermissions = RingController.ensurePermissions,
    this.scan = scanRings,
  });
  final RingController ring;
  final Future<bool> Function() ensurePermissions;
  final Stream<FoundRing> Function() scan;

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

  /// Goes up when the page starts over or is left. Work that began under an older number must stop.
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final run = ++_run;
    await _scan?.cancel();
    if (run != _run) return;
    _patience?.cancel();
    setState(() {
      _found.clear();
      _picked = null;
      _error = null;
      _problem = _Problem.none;
      _waitedLong = false;
    });
    final denied = kDemo
        ? demoScene == 'pair-denied' && !_demoAllowed
        : !await widget.ensurePermissions();
    if (run != _run) return;
    if (denied) {
      setState(() => _problem = _Problem.denied);
      return;
    }
    // After about 20 seconds with no ring, the tips become a short list.
    _patience = Timer(const Duration(seconds: 20), () {
      if (mounted) setState(() => _waitedLong = true);
    });
    final stream = kDemo && demoScene == 'pair-none'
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
        : widget.scan();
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

  Future<void> _allow() async {
    if (kDemo) {
      // Demo: pretend permission was granted; never ask the system.
      _demoAllowed = true;
      await _start();
      return;
    }
    final run = _run;
    final allowed = await widget.ensurePermissions();
    if (run != _run) return;
    if (!allowed) await openAppSettings();
    if (run == _run) await _start();
  }

  void _trySample() {
    _run++;
    unawaited(_scan?.cancel());
    _patience?.cancel();
    seedDemo(widget.ring, scene: 'full');
  }

  Future<void> _use() async {
    final r = _found[_picked];
    if (r == null) return;
    Haptics.commit();
    setState(() => _connecting = true);
    await _scan?.cancel();
    if (kDemo) {
      await Future<void>.delayed(const Duration(seconds: 1));
      seedDemo(widget.ring, scene: 'full');
      return;
    }
    await widget.ring.choose(r, onFirstConnect: Haptics.result);
  }

  @override
  void dispose() {
    _run++;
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
    return BrandPage(
      title: denied ? 'Allow Bluetooth' : 'Find your ring',
      maxWidth: 560,
      pinned: [
        if (denied)
          PrimaryButton(
            'Allow Bluetooth',
            icon: Icons.bluetooth,
            onPressed: _allow,
          )
        else
          PrimaryButton(
            'Use this ring',
            icon: Icons.link,
            busy: _connecting,
            onPressed: _picked == null ? null : _use,
          ),
        const SizedBox(height: 4),
        TextAction(
          'Scan again',
          icon: Icons.refresh,
          onPressed: _connecting ? null : _start,
        ),
        TextAction(
          'Try with sample data',
          onPressed: _connecting ? null : _trySample,
        ),
      ],
      children: [
        const RingGlyph(size: 56),
        const SizedBox(height: 16),
        Text(
          denied
              ? 'Bluetooth permission is needed to find your ring. Loophole uses it only to talk to the ring.'
              : 'Your ring, your data. No account and no server: Loophole talks to your ring over Bluetooth and '
                    'keeps readings in this app.',
          style: Txt.body(color: c.ink),
        ),
        const SizedBox(height: 20),
        if (_problem == _Problem.failed && _error != null) ...[
          ErrorBox(_error!, onRetry: _connecting ? null : _start),
          const SizedBox(height: 20),
        ],
        if (!denied && rings.isNotEmpty) ...[
          SectionHeading(
            rings.length == 1 ? 'Ring nearby' : 'Rings nearby',
            top: 0,
          ),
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
          const SizedBox(height: 20),
        ],
        if (!denied && rings.isEmpty && !_waitedLong)
          const LoadingRows(count: 1, label: 'Looking for rings nearby'),
        if (!denied && rings.isEmpty && _waitedLong)
          const EmptyState(
            icon: Icons.bluetooth_searching,
            title: 'No ring found yet',
            message: 'Loophole is still looking. These usually help:',
          ),
        if (!denied) ...[
          const SizedBox(height: 12),
          _Tips(numbered: _waitedLong && rings.isEmpty),
        ],
      ],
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
      child: ListRow(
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
                  child: Text('${i + 1}', style: Txt.sheetTitle(color: c.ink)),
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
