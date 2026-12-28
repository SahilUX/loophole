import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'demo.dart';
import 'demo_tour.dart';
import 'licences.dart';
import 'ring/ring_controller.dart';
import 'screens/pair_screen.dart';
import 'screens/shell.dart';
import 'ui/appearance.dart';
import 'ui/brand.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadDemoTour(
    args,
  ); // demo builds only: the screenshot tour's scene and steps
  LicenseRegistry.addLicense(extraLicences);
  final ring = RingController();
  kDemo ? seedDemo(ring) : ring.load();
  final appearance = Appearance()..load();
  runApp(LoopholeApp(ring: ring, appearance: appearance));
  runDemoTour();
}

class LoopholeApp extends StatelessWidget {
  const LoopholeApp({super.key, required this.ring, required this.appearance});
  final RingController ring;
  final Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: appearance,
      builder: (context, _, _) => MaterialApp(
        title: 'Loophole',
        debugShowCheckedModeBanner: !kDemo,
        theme: loopholeTheme(Brightness.light),
        darkTheme: loopholeTheme(Brightness.dark),
        themeMode: appearance.value,
        home: ListenableBuilder(
          listenable: ring,
          builder: (context, _) => ring.ringId == null
              ? PairScreen(ring: ring)
              : Shell(ring: ring, appearance: appearance),
        ),
      ),
    );
  }
}
