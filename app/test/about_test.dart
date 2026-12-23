import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/screens/about_sheet.dart';
import 'package:loophole/screens/pair_screen.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// Opens nothing: either says no, or throws the way Android does with no app for the link.
class _NoApp extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  _NoApp({required this.throws});
  final bool throws;
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => false;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    if (throws) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
    return false;
  }
}

void main() {
  test('About shows the version in pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    expect(line, 'version: $appVersion+$appBuild');
  });

  test('links in About go to the published pages, and no payment link', () {
    expect(privacyUrl, 'https://sahilsaleem.com/apps/loophole/privacy');
    expect(sourceUrl, 'https://github.com/SahilUX/loophole');
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      expect(f.readAsStringSync(), isNot(contains('ziina')), reason: f.path);
    }
  });

  test('a ring is shown by its last four characters only', () {
    expect(ringSuffix('UH_0000DEMO4F2A'), 'Ring ending 4F2A');
    expect(ringSuffix('ab'), 'Ring ending ab');
  });

  for (final throws in [false, true]) {
    testWidgets('a link no app can open shows a message (throws: $throws)', (
      t,
    ) async {
      final before = UrlLauncherPlatform.instance;
      addTearDown(() => UrlLauncherPlatform.instance = before);
      final fake = _NoApp(throws: throws);
      UrlLauncherPlatform.instance = fake;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () =>
                    openLink(c, Uri.parse('mailto:$feedbackAddress')),
                child: const Text('Send feedback'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Send feedback'));
      await t.pump();
      expect(fake.opened, ['mailto:$feedbackAddress']);
      expect(find.text('Couldn\'t open a mail app.'), findsOneWidget);
    });
  }
}
