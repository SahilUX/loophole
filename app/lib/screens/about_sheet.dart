import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ui/brand.dart';
import '../ui/components.dart';

/// Kept in step with `version:` in pubspec.yaml (test/about_test.dart checks it).
const appVersion = '1.1.0';
const appBuild = '2';

const websiteUrl = 'https://sahilsaleem.com';
const privacyUrl = 'https://sahilsaleem.com/apps/loophole/privacy';
const sourceUrl = 'https://github.com/SahilUX/loophole';
const feedbackAddress = 'support@sahilsaleem.com'; // public-ok: the owner's published support address (D18)

/// Opens a link in the browser or the mail app. The app itself sends nothing.
Future<void> openLink(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  bool ok;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on PlatformException {
    ok = false; // Android throws when no app handles the link (no mail app, say)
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

/// The standard About, in the standard order.
void showAboutSheet(BuildContext context) => showBrandSheet<void>(
  context,
  title: 'About',
  tall: true,
  builder: (context) {
    final c = context.brand;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              'assets/icon/loophole.png',
              width: 88,
              height: 88,
              semanticLabel: 'Loophole app icon',
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: CustomPaint(
            foregroundPainter: _PinkRing(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              child: Text('Loophole', style: Txt.display(48, color: c.ink)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Version $appVersion ($appBuild)',
              style: Txt.rowTitle(color: c.ink),
            ),
            const SizedBox(width: 10),
            const BrandTag('Alpha'),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Use your Ring AIR without the vendor app or an account.',
          textAlign: TextAlign.center,
          style: Txt.body(color: c.ink),
        ),
        const SizedBox(height: 16),
        Center(
          child: Semantics(
            link: true,
            child: InkWell(
              onTap: () => openLink(context, Uri.parse(websiteUrl)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Column(
                  children: [
                    Text.rich(
                      TextSpan(
                        style: Txt.text(
                          18,
                          weight: FontWeight.w700,
                          color: c.ink,
                        ),
                        children: const [
                          TextSpan(text: 'Made by '),
                          TextSpan(
                            text: 'Sahil Saleem',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Icon(Icons.north_east, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    const HandUnderline(width: 140),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        RowGroup(
          children: [
            BrandRow(
              leading: Icons.shield_outlined,
              title: 'Privacy policy',
              subtitle: 'Opens in your browser',
              external: true,
              onTap: () => openLink(context, Uri.parse(privacyUrl)),
            ),
            BrandRow(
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
            BrandRow(
              leading: Icons.description_outlined,
              title: 'Open-source licences',
              subtitle: 'GPL-3.0-or-later and the libraries it uses',
              chevron: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const LicensePage(
                    applicationName: 'Loophole',
                    applicationVersion: '$appVersion ($appBuild)',
                    applicationLegalese: 'GPL-3.0-or-later. Not affiliated with or endorsed by Ultrahuman.',
                  ),
                ),
              ),
            ),
            BrandRow(
              leading: Icons.code,
              title: 'GitHub',
              subtitle: 'SahilUX/loophole',
              external: true,
              onTap: () => openLink(context, Uri.parse(sourceUrl)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'Not affiliated with or endorsed by Ultrahuman. Not a medical device.',
          textAlign: TextAlign.center,
          style: Txt.meta(color: c.mute),
        ),
      ],
    );
  },
);

/// A loose hand-drawn pink ring round the name: a mark, never a fill behind words.
class _PinkRing extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(0, 0, s.width, s.height);
    final p = Path()
      ..moveTo(r.width * 0.55, r.top + 2)
      ..cubicTo(
        r.width * 1.02,
        r.top - 2,
        r.width + 4,
        r.height * 0.9,
        r.width * 0.5,
        r.height - 1,
      )
      ..cubicTo(-6, r.height + 2, -4, r.top + 4, r.width * 0.62, r.top + 6);
    canvas.drawPath(
      p,
      Paint()
        ..color = Brand.pink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PinkRing o) => false;
}
