import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/screens/about_sheet.dart';
import 'package:loophole/screens/pair_screen.dart';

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
}
