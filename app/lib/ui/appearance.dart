// The app's own light and dark themes, both in the brand palette. System follows the phone's light or dark setting,
// never its colours.
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Appearance extends ValueNotifier<ThemeMode> {
  Appearance() : super(ThemeMode.system);

  static const _key = 'appearance';

  Future<void> load() async {
    final v = (await SharedPreferences.getInstance()).getString(_key);
    value = switch (v) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> set(ThemeMode mode) async {
    value = mode;
    await (await SharedPreferences.getInstance()).setString(_key, mode.name);
  }
}
