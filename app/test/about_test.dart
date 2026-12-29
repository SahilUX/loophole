import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/screens/about_sheet.dart';
import 'package:loophole/screens/pair_screen.dart';
import 'package:loophole/ui/brand.dart';
import 'package:loophole/ui/components.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// Opens nothing: says no, or throws the way Android does with no app for the link, or claims it [opens].
class _NoApp extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  _NoApp({this.throws = false, this.opens = false});
  final bool throws, opens;
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => false;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    if (throws) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
    return opens;
  }
}

void main() {
  test('About shows the version in pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    expect(line, 'version: $appVersion+$appBuild');
  });

  test('links in About go to the published pages', () {
    expect(privacyUrl, 'https://sahilsaleem.com/apps/loophole/privacy');
    expect(sourceUrl, 'https://github.com/SahilUX/loophole');
    expect(supportUrl, 'https://pay.ziina.com/sahil');
  });

  testWidgets(
    'Support my work is the last row on Android, and not on iOS',
    variant: TargetPlatformVariant(const {
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
    (t) async {
      final fake = _NoApp(opens: true);
      UrlLauncherPlatform.instance = fake;
      await t.pumpWidget(
        MaterialApp(
          theme: loopholeTheme(Brightness.light),
          home: const AboutScreen(),
        ),
      );
      expect(find.text('GitHub', skipOffstage: false), findsOneWidget);
      final row = find.text('Support my work', skipOffstage: false);
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        expect(row, findsNothing);
        return;
      }
      final titles = t
          .widgetList<ListRow>(find.byType(ListRow, skipOffstage: false))
          .map((r) => r.title);
      expect(titles.last, 'Support my work');
      await t.ensureVisible(row);
      await t.pump();
      await t.tap(row);
      await t.pump();
      expect(fake.opened, [supportUrl]);
    },
  );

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
