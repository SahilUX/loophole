// Light or dark, both in the brand palette. There is no "use system colours" option (design.md 1e.4): until the
// person picks one, the app starts in whichever of the two the phone is in.
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Appearance extends ValueNotifier<Brightness?> {
  Appearance() : super(null);

  static const _key = 'appearance';

  Future<void> load() async {
    final v = (await SharedPreferences.getInstance()).getString(_key);
    value = switch (v) {
      'light' => Brightness.light,
      'dark' => Brightness.dark,
      _ => null,
    };
  }

  Future<void> set(Brightness b) async {
    value = b;
    await (await SharedPreferences.getInstance()).setString(
      _key,
      b == Brightness.dark ? 'dark' : 'light',
    );
  }

  ThemeMode get mode => switch (value) {
    Brightness.light => ThemeMode.light,
    Brightness.dark => ThemeMode.dark,
    null => ThemeMode.system,
  };
}
