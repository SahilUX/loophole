// Loophole's standard components (sahilsaleem.com design.md section 1f), in the brand (brand.dart). Every screen
// uses these; none draws its own row, button, chip, switch row or sheet. Only the accent is Loophole's own.
// Where they go and how much weight they get is section 1e: one filled CTA per flow, pinned at the bottom; one
// hero per page; lists of roomy rows; edits as icons; destructive actions alone at the end of the content, in
// red, with an icon that says what happens and a confirm; neutral actions as plain text.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'haptics.dart';

const gutter = 20.0;

/// Shared timing: one soft ease-out, 100 ms in and 150 ms out for presses (1f.0).
const _ease = Cubic(.2, .8, .2, 1);
const _pressIn = Duration(milliseconds: 100);
const _pressOut = Duration(milliseconds: 150);

/// The 3-wide keyboard focus ring, 2 outside the shape and following its radius. Shown for keyboard, D-pad
/// and switch access only, never for touch (1f.0).
class FocusRing extends StatefulWidget {
  const FocusRing({super.key, required this.child, this.radius = 26});
  final Widget child;
  final double radius;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_mode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_mode);
    super.dispose();
  }

  void _mode(FocusHighlightMode _) {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final show =
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => _focused = f),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (show)
            Positioned(
              left: -5,
              top: -5,
              right: -5,
              bottom: -5,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: context.brand.focus, width: 3),
                    borderRadius: BorderRadius.circular(widget.radius + 5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A filled button's press: scale to 0.98 and 85% opacity. Disabled: 40% opacity, no feedback.
class _FilledFeedback extends StatefulWidget {
  const _FilledFeedback({required this.builder, required this.enabled});
  final Widget Function(WidgetStatesController states) builder;
  final bool enabled;

  @override
  State<_FilledFeedback> createState() => _FilledFeedbackState();
}

class _FilledFeedbackState extends State<_FilledFeedback> {
  final _states = WidgetStatesController();
  bool _down = false;

  @override
  void initState() {
    super.initState();
    _states.addListener(() {
      final d = _states.value.contains(WidgetState.pressed);
      if (d != _down) setState(() => _down = d);
    });
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final d = reduce ? Duration.zero : (_down ? _pressIn : _pressOut);
    return Opacity(
      opacity: widget.enabled ? 1 : 0.4,
      child: AnimatedScale(
        scale: _down ? 0.98 : 1,
        duration: d,
        curve: _ease,
        child: AnimatedOpacity(
          opacity: _down ? 0.85 : 1,
          duration: d,
          curve: _ease,
          child: widget.builder(_states),
        ),
      ),
    );
  }
}

/// The shape every big button shares (1f.5, 1f.7): full width up to 560, 52 tall, a capsule, one line.
Widget _bigButton(
  BuildContext context, {
  required String label,
  required VoidCallback? onPressed,
  required Color fill,
  required Color onFill,
  IconData? icon,
  bool busy = false,
}) {
  final enabled = onPressed != null && !busy;
  return FocusRing(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: _FilledFeedback(
          enabled: onPressed != null,
          builder: (states) => FilledButton(
            statesController: states,
            onPressed: enabled ? onPressed : (busy ? () {} : null),
            style: FilledButton.styleFrom(
              backgroundColor: fill,
              foregroundColor: onFill,
              disabledBackgroundColor: fill,
              disabledForegroundColor: onFill,
              overlayColor: Colors.transparent,
              shape: const StadiumBorder(),
              textStyle: Txt.button(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy) ...[
                  SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: onFill,
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else if (icon != null) ...[
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The one filled button on a flow (1f.5): ink with the ground colour on it. Busy shows a spinner in place of
/// the icon and blocks input; the label stays.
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
    return _bigButton(
      context,
      label: label,
      onPressed: onPressed,
      fill: c.ink,
      onFill: c.onInk,
      icon: icon,
      busy: busy,
    );
  }
}

/// A destructive action (1f.7): alone at the end of the page content, filled red, with an icon that says what
/// happens (a trash can only when something is deleted). It always opens a confirm first.
class DestructiveButton extends StatelessWidget {
  const DestructiveButton(
    this.label, {
    super.key,
    required this.icon,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Semantics(
      hint: 'Asks to confirm',
      child: _bigButton(
        context,
        label: label,
        onPressed: onPressed,
        fill: c.danger,
        onFill: c.onDanger,
        icon: icon,
      ),
    );
  }
}

/// A plain-text secondary action (1f.6): words only, 44 tall, no fill or box. Ink for a normal action, muted
/// for a quiet one. Pressed: 60% opacity.
class TextAction extends StatelessWidget {
  const TextAction(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.quiet = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final fg = quiet ? c.mute : c.ink;
    return FocusRing(
      radius: 22,
      child: Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: TextButton(
          onPressed: onPressed,
          style: ButtonStyle(
            foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.pressed)
                  ? fg.withValues(alpha: 0.6)
                  : fg,
            ),
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            textStyle: WidgetStatePropertyAll(Txt.action()),
            minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 14),
            ),
            animationDuration: _pressOut,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 6),
              ],
              Flexible(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The dock that holds a pinned CTA (1f.5): ground, 12 above, 16 at the sides, 16 below plus the safe area.
/// An optional detail line says what the button will do, or why it is off.
class PinnedBar extends StatelessWidget {
  const PinnedBar({super.key, required this.children, this.detail});
  final List<Widget> children;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Container(
      color: c.ground,
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (detail != null) ...[
            Text(
              detail!,
              textAlign: TextAlign.center,
              style: Txt.meta(color: c.mute),
            ),
            const SizedBox(height: 6),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// A group heading (1f.9): 15, bold, muted, sentence case, no line. 28 above (16 right under the hero).
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key, this.top = 28});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 6),
    child: Semantics(
      header: true,
      child: Text(text, style: Txt.section(color: context.brand.mute)),
    ),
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
    child: FocusRing(
      radius: 28,
      child: Material(
        color: Brand.amber,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          highlightColor: Brand.black.withValues(alpha: 0.06),
          child: Padding(padding: const EdgeInsets.all(22), child: child),
        ),
      ),
    ),
  );
}

/// An inline error (1f.14): a danger-tint box, a bold line in danger saying what failed, one sentence saying
/// what to do, and an optional "Try again". [message] is split at its first full stop into those two parts.
class ErrorBox extends StatelessWidget {
  const ErrorBox(this.message, {super.key, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final cut = message.indexOf('. ');
    final head = cut < 0 ? message : message.substring(0, cut + 1);
    final rest = cut < 0 ? null : message.substring(cut + 2).trim();
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: c.dangerTint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              head,
              style: Txt.text(16, weight: FontWeight.w700, color: c.danger),
            ),
            if (rest != null && rest.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(rest, style: Txt.body(color: c.ink)),
            ],
            if (onRetry != null)
              Transform.translate(
                offset: const Offset(-14, 0),
                child: TextAction('Try again', onPressed: onRetry),
              ),
          ],
        ),
      ),
    );
  }
}

enum ChipKind { neutral, accent, warning, danger }

/// A status chip (1f.13): a short state word, 24 tall, radius 6, never a pill, never tappable.
class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.kind = ChipKind.neutral});
  final String text;
  final ChipKind kind;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final (fill, fg) = switch (kind) {
      ChipKind.neutral => (c.fill, c.ink),
      ChipKind.accent => (Brand.amber, Brand.onAccent),
      ChipKind.warning => (Brand.amber, Brand.onAccent),
      ChipKind.danger => (c.dangerTint, c.danger),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          text,
          maxLines: 1,
          style: Txt.label(color: fg, weight: FontWeight.w800),
        ),
      ),
    );
  }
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

/// The pressed look rows share (1f.8): a surface fill behind the whole row, radius 14, reaching 8 from the
/// page edges (12 past the content, which sits 20 in). Enter and space activate it from a keyboard.
class PressFill extends StatefulWidget {
  const PressFill({
    super.key,
    required this.child,
    required this.onTap,
    this.bleed = 12,
    this.label,
  });
  final Widget child;
  final VoidCallback? onTap;

  /// How far the pressed fill reaches past the child on each side.
  final double bleed;

  /// Screen-reader label for the whole thing (its contents are then not read separately).
  final String? label;

  @override
  State<PressFill> createState() => _PressFillState();
}

class _PressFillState extends State<PressFill> {
  bool _down = false;

  void _set(bool d) {
    if (d != _down && mounted) setState(() => _down = d);
  }

  @override
  Widget build(BuildContext context) {
    final tap = widget.onTap;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final ring = FocusRing(
      radius: 14,
      child: FocusableActionDetector(
        enabled: tap != null,
        mouseCursor: tap == null ? MouseCursor.defer : SystemMouseCursors.click,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              tap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: tap == null ? null : (_) => _set(true),
          onTapUp: tap == null ? null : (_) => _set(false),
          onTapCancel: tap == null ? null : () => _set(false),
          onTap: tap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -widget.bleed,
                right: -widget.bleed,
                top: 0,
                bottom: 0,
                child: AnimatedContainer(
                  duration: reduce
                      ? Duration.zero
                      : (_down ? _pressIn : _pressOut),
                  decoration: BoxDecoration(
                    color: _down ? context.brand.fill : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              widget.child,
            ],
          ),
        ),
      ),
    );
    final label = widget.label;
    if (label == null) return ring;
    return Semantics(
      button: tap != null,
      label: label,
      excludeSemantics: true,
      child: ring,
    );
  }
}

/// One roomy row (1f.8): an optional leading icon, the name over one detail line, then a value, a chevron when
/// it opens a page or sheet, or an arrow out when it leaves the app. No box and no divider.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.value,
    this.onTap,
    this.chevron = false,
    this.external = false,
    this.enabled = true,
  });
  final String title;
  final String? subtitle;
  final IconData? leading;
  final Widget? trailing;
  final String? value;
  final VoidCallback? onTap;
  final bool chevron, external, enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Semantics(
      button: onTap != null,
      link: external,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: PressFill(
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: subtitle == null ? 56 : 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  if (leading != null) ...[
                    SizedBox(
                      width: 40,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Icon(leading, size: 24, color: c.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Txt.rowTitle(color: c.ink),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Txt.meta(color: c.mute),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 12),
                    Text(value!, style: Txt.meta(color: c.mute)),
                  ],
                  if (trailing != null) ...[
                    const SizedBox(width: 12),
                    trailing!,
                  ],
                  if (chevron)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(Icons.chevron_right, size: 20, color: c.mute),
                    ),
                  if (external)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(Icons.north_east, size: 20, color: c.mute),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rows 4 apart, with no box round them and no lines between them.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(height: 4),
        children[i],
      ],
    ],
  );
}

/// A switch row (1f.10): the label, an optional detail line, the switch at the right. The whole row toggles.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final changed = onChanged;
    final change = changed == null
        ? null
        : (bool v) {
            Haptics.toggle();
            changed(v);
          };
    return MergeSemantics(
      child: Opacity(
        opacity: change == null ? 0.4 : 1,
        child: PressFill(
          onTap: change == null ? null : () => change(!value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: Txt.rowTitle(color: c.ink)),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(subtitle!, style: Txt.meta(color: c.mute)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ExcludeFocus(
                    child: Switch(value: value, onChanged: change),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The segmented control (1f.10): a surface track, the selected segment filled with the primary ink. For two to
/// four choices that change the page in place.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.expand = true,
  });
  final List<T> values;
  final List<String> labels;
  final T? selected;
  final ValueChanged<T>? onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final reduce = MediaQuery.disableAnimationsOf(context);
    Widget seg(int i) {
      final on = values[i] == selected;
      final changed = onChanged;
      final change = changed == null
          ? null
          : () {
              if (!on) Haptics.selection();
              changed(values[i]);
            };
      return Semantics(
        selected: on,
        button: true,
        inMutuallyExclusiveGroup: true,
        child: FocusRing(
          radius: 10,
          child: FocusableActionDetector(
            enabled: change != null,
            actions: {
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  change?.call();
                  return null;
                },
              ),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: change,
              child: AnimatedContainer(
                duration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: _ease,
                constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: on ? c.ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  labels[i],
                  maxLines: 1,
                  style: Txt.action(color: on ? c.onInk : c.ink),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Opacity(
      opacity: onChanged == null ? 0.4 : 1,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c.fill,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            for (var i = 0; i < values.length; i++)
              expand ? Expanded(child: seg(i)) : seg(i),
          ],
        ),
      ),
    );
  }
}

/// An empty state (1f.14): a 64 icon, a title, one sentence on what goes here and how it gets here, then the
/// page's one action if it has no pinned CTA.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title, message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 24),
      child: Column(
        children: [
          ExcludeSemantics(child: Icon(icon, size: 64, color: c.mute)),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Txt.sheetTitle(color: c.ink),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Txt.body(color: c.mute),
          ),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

/// Loading (1f.14): skeleton rows in the shape of the real ones, pulsing, after a 300 ms grace so fast loads
/// never flash. [label] says what is happening.
class LoadingRows extends StatefulWidget {
  const LoadingRows({super.key, this.count = 2, this.label});
  final int count;
  final String? label;

  @override
  State<LoadingRows> createState() => _LoadingRowsState();
}

class _LoadingRowsState extends State<LoadingRows>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _pulse.value = 0.55;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
    Widget block(double w, double h, double r) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(r),
      ),
    );
    return Semantics(
      label: widget.label ?? 'Loading',
      liveRegion: true,
      child: AnimatedOpacity(
        opacity: _shown ? 1 : 0,
        duration: const Duration(milliseconds: 150),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.label != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ExcludeSemantics(
                  child: Text(widget.label!, style: Txt.meta(color: c.mute)),
                ),
              ),
            ExcludeSemantics(
              child: FadeTransition(
                opacity: Tween(begin: 0.55, end: 1.0).animate(_pulse),
                child: LayoutBuilder(
                  builder: (context, box) => Column(
                    children: [
                      for (var i = 0; i < widget.count; i++)
                        SizedBox(
                          height: 72,
                          child: Row(
                            children: [
                              block(40, 40, 20),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    block((box.maxWidth - 54) * 0.6, 14, 6),
                                    const SizedBox(height: 8),
                                    block((box.maxWidth - 54) * 0.4, 12, 6),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Progress (1f.14): a 10 tall bar with an accent fill and a line saying what is happening. [value] null when
/// the amount is unknown.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.label, this.value});
  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: value,
            minHeight: 10,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Text(label, style: Txt.meta(color: context.brand.mute)),
        ),
      ],
    ),
  );
}

/// A sheet over the current screen (1f.11): raised, top corners 28, a grabber, the title, Done at the top right
/// and an optional pinned CTA. Drag down or tap outside to close.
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
    useRootNavigator: true, // over the tab bar
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: BoxConstraints(maxWidth: wide ? 640 : double.infinity),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 300),
      reverseDuration: Duration(milliseconds: 250),
      curve: _ease,
    ),
    builder: (context) {
      final c = context.brand;
      final body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 8),
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: c.mute.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 12, 6, 4),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: Txt.sheetTitle(color: c.ink)),
                  ),
                ),
                ?titleTrailing,
                TextAction(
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
          if (pinned != null)
            Readable(max: 560, child: PinnedBar(children: [pinned(context)])),
        ],
      );
      return tall ? SizedBox(height: size.height * 0.92, child: body) : body;
    },
  );
}

/// The confirm dialog (1f.11): a question naming the thing, one sentence on what happens, then the one filled
/// action (red when destructive) and Cancel under it. Cancel is the default for Escape and Back. Resolves true
/// only when confirmed.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  required IconData icon,
  bool destructive = true,
}) async {
  final reduce = MediaQuery.disableAnimationsOf(context);
  final c = context.brand;
  final ok = await showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Cancel',
    barrierColor: c.scrim,
    transitionDuration: reduce
        ? Duration.zero
        : const Duration(milliseconds: 300),
    transitionBuilder: (context, a, _, child) {
      final t = CurvedAnimation(parent: a, curve: _ease);
      return FadeTransition(
        opacity: t,
        child: ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.0).animate(t),
          child: child,
        ),
      );
    },
    pageBuilder: (context, _, _) {
      final c = context.brand;
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Material(
                color: c.raised,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: Txt.sheetTitle(color: c.ink)),
                      ),
                      const SizedBox(height: 10),
                      Text(message, style: Txt.body(color: c.mute)),
                      const SizedBox(height: 24),
                      destructive
                          ? DestructiveButton(
                              confirm,
                              icon: icon,
                              onPressed: () => Navigator.of(context).pop(true),
                            )
                          : PrimaryButton(
                              confirm,
                              icon: icon,
                              onPressed: () => Navigator.of(context).pop(true),
                            ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextAction(
                          'Cancel',
                          onPressed: () => Navigator.of(context).pop(false),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  return ok == true;
}

/// Content width on big windows (iPad, the inner iPhone Duo display): readable, centred.
class Readable extends StatelessWidget {
  const Readable({super.key, required this.child, this.max = 720});
  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor:
        1, // never grow taller than the child (it may sit in a bottom bar)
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

/// Steps through days or nights in place: an arrow either side of the shown date. Sits first in the content,
/// under the page title, because the bar has room for one action only.
class DateStepper extends StatelessWidget {
  const DateStepper({
    super.key,
    required this.label,
    required this.backLabel,
    required this.nextLabel,
    this.onBack,
    this.onNext,
  });
  final String label, backLabel, nextLabel;
  final VoidCallback? onBack, onNext;

  static VoidCallback? _step(VoidCallback? step) => step == null
      ? null
      : () {
          Haptics.selection();
          step();
        };

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    return Row(
      children: [
        IconButton(
          tooltip: backLabel,
          onPressed: _step(onBack),
          icon: Icon(
            Icons.chevron_left,
            color: onBack == null ? c.mute : c.ink,
          ),
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Txt.rowTitle(color: c.ink),
            ),
          ),
        ),
        IconButton(
          tooltip: nextLabel,
          onPressed: _step(onNext),
          icon: Icon(
            Icons.chevron_right,
            color: onNext == null ? c.mute : c.ink,
          ),
        ),
      ],
    );
  }
}
