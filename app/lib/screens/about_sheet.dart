import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ui/brand.dart';
import '../ui/components.dart';
import '../ui/page.dart';

/// Kept in step with `version:` in pubspec.yaml (test/about_test.dart checks it).
const appVersion = '1.1.0';
const appBuild = '3';

const websiteUrl = 'https://sahilsaleem.com';
const privacyUrl = 'https://sahilsaleem.com/apps/loophole/privacy';
const sourceUrl = 'https://github.com/SahilUX/loophole';
const supportUrl = 'https://pay.ziina.com/sahil';
const feedbackAddress = 'support@sahilsaleem.com'; // public-ok: the owner's published support address (D18)

/// Opens a link in the browser or the mail app. The app itself sends nothing.
Future<void> openLink(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  bool ok;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on PlatformException {
    ok =
        false; // Android throws when no app handles the link (no mail app, say)
  }
  if (!ok && messenger != null && messenger.mounted) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Couldn\'t open ${uri.scheme == 'mailto' ? 'a mail app' : 'the browser'}.',
        ),
      ),
    );
  }
}

/// The standard About (1f.15), in the standard order, as its own page.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return BrandPage(
      title: 'About',
      maxWidth: 560,
      children: [
        const SizedBox(height: 8),
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset(
              'assets/icon/loophole.png',
              width: 96,
              height: 96,
              semanticLabel: 'Loophole app icon',
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Loophole',
          textAlign: TextAlign.center,
          style: Txt.sheetTitle(color: c.ink),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Version $appVersion ($appBuild)',
              style: Txt.meta(color: c.mute),
            ),
            const SizedBox(width: 8),
            const StatusChip('Alpha'),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Use your Ring AIR without the vendor app or an account.',
          textAlign: TextAlign.center,
          style: Txt.body(color: c.ink),
        ),
        const SizedBox(height: 20),
        RowGroup(
          children: [
            ListRow(
              leading: Icons.person_outline,
              title: 'Made by Sahil Saleem',
              subtitle: 'sahilsaleem.com',
              external: true,
              onTap: () => openLink(context, Uri.parse(websiteUrl)),
            ),
            ListRow(
              leading: Icons.shield_outlined,
              title: 'Privacy policy',
              subtitle: 'Opens in your browser',
              external: true,
              onTap: () => openLink(context, Uri.parse(privacyUrl)),
            ),
            ListRow(
              leading: Icons.mail_outline,
              title: 'Send feedback',
              subtitle: feedbackAddress,
              external: true,
              onTap: () => openLink(
                context,
                Uri(
                  scheme: 'mailto',
                  path: feedbackAddress,
                  query: 'subject=Loophole%20$appVersion%20feedback',
                ),
              ),
            ),
            ListRow(
              leading: Icons.description_outlined,
              title: 'Open-source licences',
              subtitle: 'GPL-3.0-or-later and the libraries it uses',
              chevron: true,
              onTap: () => pushPage<void>(
                context,
                title: 'Licences',
                builder: (_) => const LicencesScreen(),
              ),
            ),
            ListRow(
              leading: Icons.code,
              title: 'GitHub',
              subtitle: 'SahilUX/loophole',
              external: true,
              onTap: () => openLink(context, Uri.parse(sourceUrl)),
            ),
            // Not on iOS: App Review treats a tip to the developer as an In-App Purchase.
            if (defaultTargetPlatform == TargetPlatform.android)
              ListRow(
                leading: Icons.favorite_outline,
                title: 'Support my work',
                subtitle: 'Optional, and unlocks nothing',
                external: true,
                onTap: () => openLink(context, Uri.parse(supportUrl)),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'GPL-3.0-or-later. Not affiliated with or endorsed by Ultrahuman. Not a medical device.',
          textAlign: TextAlign.center,
          style: Txt.meta(color: c.mute),
        ),
      ],
    );
  }
}

/// Every licence the app ships, one row per package, each opening its text. Brand rows in place of Flutter's
/// own licence page.
class LicencesScreen extends StatefulWidget {
  const LicencesScreen({super.key});

  @override
  State<LicencesScreen> createState() => _LicencesScreenState();
}

class _LicencesScreenState extends State<LicencesScreen> {
  late final Future<Map<String, List<String>>> _all = _collect();

  static Future<Map<String, List<String>>> _collect() async {
    final out = <String, List<String>>{};
    await for (final e in LicenseRegistry.licenses) {
      final text = e.paragraphs.map((p) => p.text).join('\n\n');
      for (final pkg in e.packages) {
        (out[pkg] ??= []).add(text);
      }
    }
    final keys = out.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return {for (final k in keys) k: out[k]!};
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _all,
    builder: (context, snap) {
      final all = snap.data;
      return BrandPage(
        title: 'Licences',
        children: [
          if (all == null)
            const LoadingRows(count: 6, label: 'Loading licences')
          else
            RowGroup(
              children: [
                for (final MapEntry(key: pkg, value: texts) in all.entries)
                  ListRow(
                    title: pkg,
                    subtitle: texts.length == 1
                        ? '1 licence'
                        : '${texts.length} licences',
                    chevron: true,
                    onTap: () => pushPage<void>(
                      context,
                      title: pkg,
                      builder: (context) => BrandPage(
                        title: pkg,
                        children: [
                          for (final (i, t) in texts.indexed) ...[
                            if (i > 0) const SizedBox(height: 28),
                            SelectableText(
                              t,
                              style: Txt.meta(color: context.brand.ink),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
    },
  );
}
