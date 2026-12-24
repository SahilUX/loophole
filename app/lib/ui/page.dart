import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'components.dart';

/// True where the app wears iOS chrome (iPhone, iPad, iPhone Duo); Material everywhere else.
bool useCupertino(BuildContext context) {
  final p = Theme.of(context).platform;
  return p == TargetPlatform.iOS || p == TargetPlatform.macOS;
}

/// A page with the platform's own top bar (1f.3): on iOS a large title that folds into the bar as the page
/// scrolls, on Android the Material large app bar that does the same. One title per page, in the bar only.
///
/// [action] is the bar's single trailing action. [pinned] goes in a [PinnedBar] at the bottom (the page's one
/// primary action). [onRefresh] adds the platform's pull to refresh.
class BrandPage extends StatelessWidget {
  const BrandPage({
    super.key,
    required this.title,
    required this.children,
    this.action,
    this.pinned,
    this.pinnedDetail,
    this.onRefresh,
    this.maxWidth = 720,
  });
  final String title;
  final List<Widget> children;
  final Widget? action;
  final List<Widget>? pinned;
  final String? pinnedDetail;
  final Future<void> Function()? onRefresh;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.brand;
    final ios = useCupertino(context);
    final safe = MediaQuery.paddingOf(context);
    final bottom = pinned == null ? safe.bottom : 0.0;
    // Side insets keep content clear of the iPhone Duo's vertical system bar and landscape notches.
    final content = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          gutter + safe.left,
          8,
          gutter + safe.right,
          32 + bottom,
        ),
        child: Readable(
          max: maxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
    Widget scroll;
    if (ios) {
      scroll = CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title),
            leading: (ModalRoute.of(context)?.canPop ?? false)
                ? const _IosBack()
                : null,
            automaticallyImplyLeading: false,
            trailing: action,
            backgroundColor: c.ground.withValues(alpha: 0.86),
            border: null,
            stretch: true,
          ),
          if (onRefresh != null)
            CupertinoSliverRefreshControl(onRefresh: onRefresh),
          content,
          const _TitleRoom(),
        ],
      );
    } else {
      scroll = CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar.large(
            title: Text(title),
            actions: [?action, const SizedBox(width: 8)],
          ),
          content,
        ],
      );
      if (onRefresh != null) {
        scroll = RefreshIndicator(
          onRefresh: onRefresh!,
          edgeOffset: 152, // under the expanded large app bar
          child: scroll,
        );
      }
    }
    return Scaffold(
      body: scroll,
      bottomNavigationBar: pinned == null
          ? null
          : SafeArea(
              top: false,
              bottom: false,
              child: Readable(
                max: maxWidth,
                child: PinnedBar(detail: pinnedDetail, children: pinned!),
              ),
            ),
    );
  }
}

/// Empty space at the end of a page that is only a little taller than the screen. Without it, the page stops
/// scrolling while the iOS large title is half folded, and the title rests cut in two.
class _TitleRoom extends StatelessWidget {
  const _TitleRoom();

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      // The large title's height, private in cupertino_ui 1.1.8 (nav_bar.dart): it grows by a third of the text
      // scale, and there is no large title in landscape.
      final f = MediaQuery.textScalerOf(context).scale(52) / 52;
      final title = MediaQuery.orientationOf(context) == Orientation.portrait
          ? 52 * (f < 1 ? math.max(0.9, f) : 1 + (f - 1) / 3)
          : 0.0;
      final scroll =
          constraints.precedingScrollExtent -
          constraints.viewportMainAxisExtent;
      final room = scroll > 0.5 && scroll < title ? title - scroll : 0.0;
      return SliverToBoxAdapter(child: SizedBox(height: room));
    },
  );
}

/// The iOS back button: a chevron and the previous page's title. Drawn here with the Material chevron, so the
/// app needs no Cupertino icon font.
class _IosBack extends StatelessWidget {
  const _IosBack();

  @override
  Widget build(BuildContext context) {
    final tint = CupertinoTheme.of(context).primaryColor;
    final route = ModalRoute.of(context);
    final previous = route is CupertinoRouteTransitionMixin
        ? route.previousTitle
        : null;
    final style = CupertinoTheme.of(context).textTheme.navActionTextStyle
        .copyWith(color: tint);
    return Semantics(
      button: true,
      label: 'Back',
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => Navigator.maybePop(context),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.arrow_back_ios_new, size: 22, color: tint),
            const SizedBox(width: 4),
            if (previous != null)
              ValueListenableBuilder<String?>(
                valueListenable: previous,
                builder: (context, t, _) => ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    t ?? 'Back',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The bar's one trailing action: an icon button with a label for screen readers.
class BarAction extends StatelessWidget {
  const BarAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tint = Theme.of(context).colorScheme.primary;
    final child = busy
        ? SizedBox(
            width: 22,
            height: 22,
            child: useCupertino(context)
                ? CupertinoActivityIndicator(color: tint)
                : CircularProgressIndicator(strokeWidth: 2.5, color: tint),
          )
        : Icon(icon, color: tint);
    return Semantics(
      button: true,
      enabled: !busy && onPressed != null,
      label: label,
      excludeSemantics: true,
      child: IconButton(
        onPressed: busy ? null : onPressed,
        tooltip: label,
        icon: child,
        disabledColor: tint,
      ),
    );
  }
}

/// Opens [builder] as a page with the platform's push transition and back button. [title] becomes the back
/// button's label on the next page on iOS.
Future<T?> pushPage<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => Navigator.of(context).push<T>(
  useCupertino(context)
      ? CupertinoPageRoute<T>(title: title, builder: builder)
      : MaterialPageRoute<T>(builder: builder),
);
