import 'package:flutter/material.dart';

import '../ring/ring_controller.dart';
import '../ui/appearance.dart';
import '../ui/brand.dart';
import 'ring_screen.dart';
import 'sleep_screen.dart';
import 'today_screen.dart';
import 'trends_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key, required this.ring, required this.appearance});
  final RingController ring;
  final Appearance appearance;

  @override
  State<Shell> createState() => _ShellState();
}

typedef _Dest = (IconData icon, IconData selected, String label);

const _dests = <_Dest>[
  (Icons.wb_sunny_outlined, Icons.wb_sunny, 'Today'),
  (Icons.bedtime_outlined, Icons.bedtime, 'Sleep'),
  (Icons.show_chart, Icons.show_chart, 'Trends'),
  (Icons.radio_button_unchecked, Icons.trip_origin, 'Ring'),
];

class _ShellState extends State<Shell> {
  int _tab = 0;

  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final ring = widget.ring;
    final pages = [
      TodayScreen(ring: ring, openSleep: () => _go(1)),
      SleepScreen(ring: ring),
      TrendsScreen(ring: ring),
      RingScreen(ring: ring, appearance: widget.appearance),
    ];
    final body = IndexedStack(index: _tab, children: pages);
    // Wide windows (iPad, the inner iPhone Duo display, landscape) get the tabs as a side rail.
    final wide = MediaQuery.sizeOf(context).width >= 700;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _Rail(selected: _tab, onSelect: _go),
            VerticalDivider(width: 1, color: context.brand.line),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: _BottomBar(selected: _tab, onSelect: _go),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.ground,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < _dests.length; i++)
                Expanded(
                  child: _Item(
                    dest: _dests[i],
                    on: i == selected,
                    onTap: () => onSelect(i),
                    index: i,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => SafeArea(
    right: false,
    child: SizedBox(
      width: 96,
      child: Column(
        children: [
          const SizedBox(height: 24),
          for (var i = 0; i < _dests.length; i++)
            SizedBox(
              height: 76,
              child: _Item(
                dest: _dests[i],
                on: i == selected,
                onTap: () => onSelect(i),
                index: i,
              ),
            ),
        ],
      ),
    ),
  );
}

/// One tab: an amber pill behind the selected icon with #111 on it, the label under it.
class _Item extends StatelessWidget {
  const _Item({
    required this.dest,
    required this.on,
    required this.onTap,
    required this.index,
  });
  final _Dest dest;
  final bool on;
  final VoidCallback onTap;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final (icon, selectedIcon, label) = dest;
    return Semantics(
      button: true,
      selected: on,
      label: '$label, tab ${index + 1} of ${_dests.length}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: 60,
              height: 32,
              decoration: BoxDecoration(
                color: on ? Brand.amber : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                on ? selectedIcon : icon,
                size: 24,
                color: on ? Brand.onAccent : c.mute,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Txt.text(
                12,
                weight: on ? FontWeight.w800 : FontWeight.w500,
                color: on ? c.ink : c.mute,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
