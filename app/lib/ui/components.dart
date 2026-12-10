// Loophole's shared building blocks, in the brand (brand.dart). Page rules they serve (design.md section 1e):
// one filled CTA per flow, pinned at the bottom; one hero per page; lists of roomy rows; edits as icons;
// destructive actions alone at the bottom in red with a trash icon and a confirm; neutral actions as plain text.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'brand.dart';

const gutter = 20.0;

/// The page's large title, with an optional control at the top right.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Txt.title(color: context.brand.ink)),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A group heading inside a page: clearly below the title, never above it in weight.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key, this.trailing, this.top = 36});
  final String text;
  final Widget? trailing;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Txt.section(color: context.brand.ink)),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// The one filled button on a flow: ink with the ground colour on it, full width.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final enabled = onPressed != null && !busy;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: c.ink,
          foregroundColor: c.onInk,
          disabledBackgroundColor: c.fill,
          disabledForegroundColor: c.mute,
          shape: const StadiumBorder(),
          textStyle: Txt.text(17, weight: FontWeight.w700),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.mute,
                  ),
                ),
              )
            else if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

/// A neutral action: plain text, no fill, no box.
class QuietButton extends StatelessWidget {
  const QuietButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: c.ink,
        disabledForegroundColor: c.mute,
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 6)],
          Text(label),
        ],
      ),
    );
  }
}

/// A destructive action: alone at the bottom of a page, filled red with a trash icon. Confirm before acting.
class DangerButton extends StatelessWidget {
  const DangerButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.delete_outline, size: 22),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: c.danger,
          foregroundColor: c.onDanger,
          shape: const StadiumBorder(),
          textStyle: Txt.text(17, weight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// The bottom area that holds a pinned CTA: above the home indicator, never under a bar.
class PinnedBar extends StatelessWidget {
  const PinnedBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    color: context.brand.ground,
    padding: EdgeInsets.fromLTRB(
      gutter,
      12,
      gutter,
      12 + MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
  );
}

/// The one filled block on a page: amber, #111 on top.
class HeroBlock extends StatelessWidget {
  const HeroBlock({super.key, required this.child, this.onTap, this.label});
  final Widget child;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: label,
    child: Material(
      color: Brand.amber,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(22), child: child),
      ),
    ),
  );
}

/// An alert: the app's own message in a quiet block, with an icon and words (never colour alone).
class AlertBlock extends StatelessWidget {
  const AlertBlock(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: c.danger, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: Txt.body(color: c.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The luggage tag ("Experimental", "Alpha"): filled black with white words and a punched hole.
class BrandTag extends StatelessWidget {
  const BrandTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TagPainter(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 10, 5),
      child: Text(
        text,
        style: Txt.text(
          13,
          weight: FontWeight.w700,
          color: Brand.white,
          height: 1.2,
        ),
      ),
    ),
  );
}

class _TagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height;
    final path = Path()
      ..moveTo(h * 0.45, 0)
      ..lineTo(s.width - 6, 0)
      ..quadraticBezierTo(s.width, 0, s.width, 6)
      ..lineTo(s.width, h - 6)
      ..quadraticBezierTo(s.width, h, s.width - 6, h)
      ..lineTo(h * 0.45, h)
      ..lineTo(0, h / 2)
      ..close();
    final hole = Path()
      ..addOval(Rect.fromCircle(center: Offset(h * 0.5, h / 2), radius: 3));
    canvas.drawPath(
      Path.combine(PathOperation.difference, path, hole),
      Paint()..color = Brand.black,
    );
  }

  @override
  bool shouldRepaint(_TagPainter o) => false;
}

/// A hand-drawn underline (a stroke, never handwriting) under a heading on empty and first-run states.
class HandUnderline extends StatelessWidget {
  const HandUnderline({super.key, this.width = 120, this.color});
  final double width;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: CustomPaint(
        size: Size(width, 12),
        painter: _UnderlinePainter(color ?? Brand.amber),
      ),
    ),
  );
}

class _UnderlinePainter extends CustomPainter {
  _UnderlinePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(2, s.height * 0.7)
      ..cubicTo(
        s.width * 0.3,
        s.height * 0.15,
        s.width * 0.6,
        s.height * 0.95,
        s.width - 2,
        s.height * 0.35,
      );
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_UnderlinePainter o) => o.color != color;
}

/// The app's own glyph from the approved icon: an open ring and one amber dot.
class RingGlyph extends StatelessWidget {
  const RingGlyph({super.key, this.size = 40, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    // Align keeps the glyph its own size inside a list, which stretches its children.
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GlyphPainter(color ?? context.brand.ink)),
      ),
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    // Drawn on the icon's 88-unit grid: ring centre (44, 44), radius 22, gap at the top right.
    final k = s.width / 56;
    canvas.translate(-16 * k, -16 * k);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(44 * k, 44 * k), radius: 22 * k),
      -math.pi / 4 + 0.03,
      math.pi * 2 - 0.85,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5 * k
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(51.52 * k, 23.33 * k),
      5.5 * k,
      Paint()..color = Brand.amber,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter o) => o.color != color;
}

/// A number with its label under it (never above), and an optional note under that.
class Stat extends StatelessWidget {
  const Stat(
    this.value,
    this.label, {
    super.key,
    this.unit = '',
    this.note,
    this.size = 38,
    this.color,
    this.muteColor,
  });
  final String value, label, unit;
  final String? note;
  final double size;
  final Color? color, muteColor;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.brand.ink;
    final mute = muteColor ?? context.brand.mute;
    return Semantics(
      label: '$label: $value $unit${note == null ? '' : ', $note'}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: Txt.display(size, color: ink),
                ),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: Txt.text(
                      math.max(14, size * 0.4),
                      weight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: Txt.meta(color: mute)),
          if (note != null)
            Text(
              note!,
              style: Txt.text(14, weight: FontWeight.w600, color: ink),
            ),
        ],
      ),
    );
  }
}

/// One roomy row in a list: title, one line of detail, and what's at the end (a chevron, a value, a switch).
class BrandRow extends StatelessWidget {
  const BrandRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = false,
    this.external = false,
    this.enabled = true,
  });
  final String title;
  final String? subtitle;
  final IconData? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron, external, enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final fg = enabled ? c.ink : c.mute;
    return Semantics(
      button: onTap != null,
      link: external,
      enabled: enabled,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                if (leading != null) ...[
                  Icon(leading, size: 24, color: fg),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Txt.rowTitle(color: fg)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: Txt.meta(color: c.mute)),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
                if (chevron)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(Icons.chevron_right, color: c.mute),
                  ),
                if (external)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(Icons.north_east, size: 20, color: fg),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rows separated by hairlines, with no box round them.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const Divider(),
        children[i],
      ],
    ],
  );
}

/// The brand's segmented control: a quiet track with the selected segment in amber, #111 on it.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.expand = false,
  });
  final List<T> values;
  final List<String> labels;
  final T? selected;
  final ValueChanged<T>? onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    Widget seg(int i) {
      final on = values[i] == selected;
      return Semantics(
        selected: on,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onChanged == null ? null : () => onChanged!(values[i]),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(minHeight: 40, minWidth: 56),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: on ? Brand.amber : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              labels[i],
              maxLines: 1,
              style: Txt.text(
                15,
                weight: FontWeight.w700,
                color: on
                    ? Brand.onAccent
                    : (onChanged == null ? c.mute : c.ink),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (var i = 0; i < values.length; i++)
            expand ? Expanded(child: seg(i)) : seg(i),
        ],
      ),
    );
  }
}

/// A drawer over the current screen: grabber, title, Done at the top right, optional pinned CTA.
Future<T?> showBrandSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  Widget? titleTrailing,
  WidgetBuilder? pinned,
  bool tall = false,
}) {
  final size = MediaQuery.sizeOf(context);
  final wide = size.width >= 700;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: BoxConstraints(maxWidth: wide ? 640 : double.infinity),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 300),
      reverseDuration: Duration(milliseconds: 220),
    ),
    builder: (context) {
      final c = context.brand;
      final body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: c.line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 8, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: Txt.display(30, color: c.ink)),
                  ),
                ),
                ?titleTrailing,
                QuietButton(
                  'Done',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            fit: tall ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                gutter,
                8,
                gutter,
                pinned == null ? 24 + MediaQuery.paddingOf(context).bottom : 16,
              ),
              child: builder(context),
            ),
          ),
          if (pinned != null) PinnedBar(children: [pinned(context)]),
        ],
      );
      return tall ? SizedBox(height: size.height * 0.92, child: body) : body;
    },
  );
}

/// Content width on big windows (iPad, the inner iPhone Duo display): readable, centred.
class Readable extends StatelessWidget {
  const Readable({super.key, required this.child, this.max = 720});
  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1, // never grow taller than the child (it may sit in a bottom bar)
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: max),
      child: child,
    ),
  );
}

/// Two columns when the window is wide enough, one otherwise.
class Columns extends StatelessWidget {
  const Columns({super.key, required this.left, required this.right});
  final List<Widget> left, right;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (c.maxWidth < 760) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...left, ...right],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: left,
            ),
          ),
          const SizedBox(width: 40),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: right,
            ),
          ),
        ],
      );
    },
  );
}
