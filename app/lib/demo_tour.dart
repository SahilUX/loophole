// Screenshot tour for demo builds (--dart-define=LOOPHOLE_DEMO=true) only. It opens one page by itself after
// launch, so a script can photograph every page without tapping through the app by hand.
//
// The recipe arrives at launch: on Android as the entry-point arguments (`am start --esal
// dart_entrypoint_args <recipe>`), on iOS as a launch argument (`-loopholeTour <recipe>`, which the debug
// build's AppDelegate writes to a file in the temporary folder). A recipe is comma-separated:
//
//   full,tap:Sleep,tap:All+nights      scene `full`, tap the Sleep tab, then "All nights" (+ is a space)
//   full,tap:Ring,drag:2000            drag the page up 2000 points, slowly, so it doesn't fling
//
// A tap finds visible text, a semantics label or a tooltip and taps its centre with a real pointer event.
// Nothing here runs unless the app was built in demo mode.
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

import 'demo.dart';

/// The steps after the scene, read once at launch.
List<String> _steps = const [];

/// Reads the recipe and sets [demoScene] from it. Returns quickly when there is none.
Future<void> loadDemoTour(List<String> args) async {
  if (!kDemo) return;
  var recipe = args.join(',');
  if (recipe.isEmpty) {
    try {
      final f = File(
        '${(await getTemporaryDirectory()).path}/loophole_tour.txt',
      );
      recipe = f.existsSync() ? f.readAsStringSync().trim() : '';
    } catch (_) {
      recipe = '';
    }
  }
  final parts = recipe
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  debugPrint('demo tour: "$recipe"');
  if (parts.isEmpty) return;
  demoScene = parts.first;
  _steps = parts.skip(1).toList();
}

/// Runs the steps once the first frame is up.
void runDemoTour() {
  if (!kDemo || _steps.isEmpty) return;
  final steps = _steps;
  _steps = const [];
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    for (final s in steps) {
      debugPrint('demo tour step: $s');
      final i = s.indexOf(':');
      final verb = i < 0 ? s : s.substring(0, i);
      final arg = i < 0 ? '' : s.substring(i + 1).replaceAll('+', ' ');
      switch (verb) {
        case 'tap':
          await _tap(arg);
        case 'drag':
          await _drag(double.tryParse(arg) ?? 600);
        case 'wait':
          await Future<void>.delayed(
            Duration(milliseconds: int.tryParse(arg) ?? 500),
          );
      }
      await Future<void>.delayed(const Duration(milliseconds: 900));
    }
  });
}

int _pointer = 9000;

bool _matches(Widget w, String label) => switch (w) {
  Text(:final data?) => data == label,
  RichText(:final text) => text.toPlainText() == label,
  Semantics(:final properties) =>
    properties.label == label ||
        (properties.label?.startsWith('$label: ') ?? false),
  Tooltip(:final message?) => message == label,
  _ => false,
};

Future<void> _tap(String label, {bool scrolled = false}) async {
  final binding = WidgetsBinding.instance;
  final root = binding.rootElement;
  if (root == null) return;
  final view = binding.platformDispatcher.implicitView;
  if (view == null) return;
  Offset? hit;
  final offscreen = <Element>[];
  void visit(Element e) {
    if (_matches(e.widget, label)) {
      offscreen.add(e);
      final ro = e.findRenderObject();
      if (ro is RenderBox && ro.attached && ro.hasSize) {
        final c = ro.localToGlobal(ro.size.center(Offset.zero));
        final result = HitTestResult();
        binding.hitTestInView(result, c, view.viewId);
        // Visible only: the box (or something inside it) is on top at its own centre.
        final onTop = result.path.any((h) {
          final t = h.target;
          if (t is! RenderObject) return false;
          RenderObject? p = t;
          while (p != null) {
            if (identical(p, ro)) return true;
            p = p.parent;
          }
          return false;
        });
        if (onTop) hit = c;
      }
    }
    e.visitChildren(visit);
  }

  root.visitChildren(visit);
  final at = hit;
  if (at == null && !scrolled && offscreen.isNotEmpty) {
    // Below the fold: scroll it into view, then try again.
    for (final e in offscreen) {
      if (e.mounted) {
        unawaited(
          Scrollable.ensureVisible(
            e,
            alignment: 0.5,
            duration: const Duration(milliseconds: 1),
          ),
        );
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return _tap(label, scrolled: true);
  }
  if (at == null) {
    debugPrint('demo tour: no visible "$label"');
    return;
  }
  final p = _pointer++;
  binding.handlePointerEvent(
    PointerDownEvent(pointer: p, position: at, viewId: view.viewId),
  );
  binding.handlePointerEvent(
    PointerUpEvent(pointer: p, position: at, viewId: view.viewId),
  );
}

Future<void> _drag(double distance) async {
  final binding = WidgetsBinding.instance;
  final view = binding.platformDispatcher.implicitView;
  if (view == null) return;
  final size = view.physicalSize / view.devicePixelRatio;
  var at = Offset(size.width / 2, size.height * 0.7);
  final p = _pointer++;
  var t = Duration.zero;
  binding.handlePointerEvent(
    PointerDownEvent(
      pointer: p,
      position: at,
      viewId: view.viewId,
      timeStamp: t,
    ),
  );
  const step = 40.0;
  for (var moved = 0.0; moved < distance; moved += step) {
    t += const Duration(milliseconds: 16);
    at = at.translate(0, -step);
    binding.handlePointerEvent(
      PointerMoveEvent(
        pointer: p,
        position: at,
        delta: const Offset(0, -step),
        viewId: view.viewId,
        timeStamp: t,
      ),
    );
    // Wrap round so a long drag never leaves the screen.
    if (at.dy < size.height * 0.2) {
      binding.handlePointerEvent(
        PointerUpEvent(
          pointer: p,
          position: at,
          viewId: view.viewId,
          timeStamp: t + const Duration(milliseconds: 600),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return _drag(distance - moved - step);
    }
    await Future<void>.delayed(const Duration(milliseconds: 4));
  }
  // Hold still before letting go, so the release has no speed and nothing flings.
  binding.handlePointerEvent(
    PointerUpEvent(
      pointer: p,
      position: at,
      viewId: view.viewId,
      timeStamp: t + const Duration(milliseconds: 600),
    ),
  );
}
