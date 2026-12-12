import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../ring/ring_controller.dart';
import '../ui/appearance.dart';
import '../ui/brand.dart';
import '../ui/page.dart';
import 'ring_screen.dart';
import 'sleep_screen.dart';
import 'today_screen.dart';
import 'trends_screen.dart';

/// The four tabs in the platform's own bar (1f.1): the iOS tab bar on iPhone, iPad and iPhone Duo; the
/// Material navigation bar on Android phones and a navigation rail on wide Android windows. Each tab keeps its
/// own stack of pages, so the bar stays while a detail page is open.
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
  final _keys = List.generate(
    _dests.length,
    (_) => GlobalKey<NavigatorState>(),
  );
  final _heroes = List.generate(_dests.length, (_) => HeroController());

  void _go(int i) {
    if (i == _tab) {
      // Tapping the open tab goes back to its first page.
      _keys[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _tab = i);
    }
  }

  Widget _root(int i) {
    final ring = widget.ring;
    return switch (i) {
      0 => TodayScreen(ring: ring, openSleep: () => _go(1)),
      1 => SleepScreen(ring: ring),
      2 => TrendsScreen(ring: ring),
      _ => RingScreen(ring: ring, appearance: widget.appearance),
    };
  }

  Widget _stack(int i, bool ios) => TickerMode(
    enabled: i == _tab,
    child: Navigator(
      key: _keys[i],
      observers: [_heroes[i]],
      onGenerateRoute: (s) => ios
          ? CupertinoPageRoute<void>(
              settings: s,
              title: _dests[i].$3,
              builder: (_) => _root(i),
            )
          : MaterialPageRoute<void>(settings: s, builder: (_) => _root(i)),
    ),
  );

  @override
  void dispose() {
    for (final h in _heroes) {
      h.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ios = useCupertino(context);
    final c = context.brand;
    final body = NavigatorPopHandler(
      onPopWithResult: (_) => _keys[_tab].currentState?.maybePop(),
      child: IndexedStack(
        index: _tab,
        children: [for (var i = 0; i < _dests.length; i++) _stack(i, ios)],
      ),
    );
    if (ios) {
      return Scaffold(
        extendBody: true, // pages scroll under the translucent bar
        body: body,
        bottomNavigationBar: CupertinoTabBar(
          currentIndex: _tab,
          onTap: _go,
          activeColor: c.tint,
          inactiveColor: c.mute,
          backgroundColor: c.ground.withValues(alpha: 0.86),
          border: Border(top: BorderSide(color: c.line, width: 0.5)),
          items: [
            for (final (icon, selected, label) in _dests)
              BottomNavigationBarItem(
                icon: Icon(icon),
                activeIcon: Icon(selected),
                label: label,
              ),
          ],
        ),
      );
    }
    final dests = [
      for (final (icon, selected, label) in _dests)
        NavigationDestination(
          icon: Icon(icon),
          selectedIcon: Icon(selected),
          label: label,
        ),
    ];
    if (MediaQuery.sizeOf(context).width >= 840) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _tab,
              onDestinationSelected: _go,
              labelType: NavigationRailLabelType.all,
              groupAlignment: -0.85,
              destinations: [
                for (final d in dests)
                  NavigationRailDestination(
                    icon: d.icon,
                    selectedIcon: d.selectedIcon,
                    label: Text(d.label),
                  ),
              ],
            ),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _go,
        destinations: dests,
      ),
    );
  }
}
