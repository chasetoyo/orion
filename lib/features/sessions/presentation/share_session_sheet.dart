import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/result.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/share_picture_palette.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/analytics/analytics.dart';
import '../../../services/analytics/analytics_event.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/export/export_providers.dart';
import '../../../services/export/picture_sharer.dart';
import '../../../widgets/rl_glass.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_share_app_mark.dart';
import '../../../widgets/rl_sheet.dart';
import '../../settings/application/units_controller.dart';
import '../../tracks/application/track_config_names.dart';
import '../application/drive_trace.dart';
import '../application/share_picture_content.dart';
import '../application/shared_route.dart';
import 'widgets/session_title.dart';
import 'widgets/share_picture.dart';

/// Sends a session as a picture: pick a shape and a background, then an app.
class ShareSessionSheet extends ConsumerStatefulWidget {
  const ShareSessionSheet({required this.session, super.key});

  final StoredSession session;

  /// Whether [session] has a figure to lead a picture with. A menu leaves
  /// Share out until it does.
  static bool canShare(StoredSession session) => session.isFreeDrive
      ? session.summary?.totalDistanceM != null
      : session.summary?.bestLapMs != null;

  static Future<void> show(
    BuildContext context, {
    required StoredSession session,
  }) => showRlSheet<void>(
    context: context,
    builder: (_) => ShareSessionSheet(session: session),
  );

  @override
  ConsumerState<ShareSessionSheet> createState() => _ShareSessionSheetState();
}

class _ShareSessionSheetState extends ConsumerState<ShareSessionSheet> {
  final Map<SharePictureShape, GlobalKey> _pictures =
      <SharePictureShape, GlobalKey>{
        for (final SharePictureShape shape in SharePictureShape.values)
          shape: GlobalKey(),
      };

  SharePictureShape _shape = SharePictureShape.tall;
  SharePicturePalette _colors = SharePicturePalette.dark;
  bool _sharing = false;
  bool _failed = false;

  /// Draws the picture on show and passes it to [send].
  Future<void> _share(
    Future<Result<void>> Function(PictureSharer sharer, Uint8List png) send, {
    required String to,
  }) async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _failed = false;
    });
    final PictureSharer sharer = ref.read(pictureSharerProvider);
    final Analytics analytics = ref.read(analyticsProvider);
    final Uint8List? png = await _png();
    final bool sent = png != null && await send(sharer, png) is Ok<void>;
    if (sent) analytics.log(AnalyticsEvent.pictureShared(to: to));
    if (!mounted) return;
    setState(() {
      _sharing = false;
      _failed = !sent;
    });
  }

  Future<Uint8List?> _png() async {
    final RenderObject? picture = _pictures[_shape]!.currentContext
        ?.findRenderObject();
    if (picture is! RenderRepaintBoundary) return null;
    final ui.Image image = await picture.toImage(
      pixelRatio: SharePictureShape.pixelRatio,
    );
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final StoredSession session = widget.session;
    final SharePictureContent? content = SharePictureContent.of(
      session,
      title: sessionTitle(session, strings),
      units: ref.watch(unitsProvider),
      strings: strings,
    );
    if (content == null) return const SizedBox.shrink();

    final AsyncValue<ApiSessionTrace>? trace = session.isFreeDrive
        ? ref.watch(driveRouteProvider(session.id))
        : null;
    final SharedRoute? route = switch (trace?.valueOrNull) {
      final ApiSessionTrace t => SharedRoute.from(t),
      null => null,
    };
    // Only once the route is here: until then there is nothing to say of it.
    final String? note = trace?.valueOrNull == null
        ? null
        : route == null
        ? strings.shareRouteTooShort
        : strings.shareRouteTrimmed;
    final List<ShareApp> apps =
        ref.watch(shareAppsProvider).valueOrNull ?? const <ShareApp>[];
    final String fileName = 'orion-${_shape.name}.png';

    return Semantics(
      label: strings.shareSheetLabel,
      explicitChildNodes: true,
      child: RlGlass(
        sheet: true,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final int rows = ((apps.length + 1) / _Targets.columns).ceil();
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                top: AppSpacing.sm + AppSpacing.xxs,
                bottom: math.max(
                  AppSpacing.xl,
                  MediaQuery.paddingOf(context).bottom + AppSpacing.sm,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const RlSheetGrabber(),
                  const SizedBox(height: AppSpacing.md),
                  _Carousel(
                    // What the controls below leave, so the apps are in reach
                    // without scrolling on all but the shortest phones.
                    height: (box.maxHeight - 180 - rows * _Targets.rowExtent)
                        .clamp(200, 400),
                    onChanged: (SharePictureShape shape) =>
                        setState(() => _shape = shape),
                    builder: (SharePictureShape shape) => RepaintBoundary(
                      key: _pictures[shape],
                      child: SharePicture(
                        shape: shape,
                        colors: _colors,
                        content: content,
                        config: session.isFreeDrive
                            ? null
                            : ref.watch(
                                trackConfigsByIdProvider,
                              )[session.trackConfigId],
                        route: route,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _Backgrounds(
                    selected: _colors,
                    onSelected: (SharePicturePalette colors) =>
                        setState(() => _colors = colors),
                  ),
                  if (note != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.page,
                      ),
                      child: Text(
                        note,
                        textAlign: TextAlign.center,
                        style: context.typography.bodySmall,
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.page,
                      vertical: AppSpacing.md,
                    ),
                    child: Divider(height: 1, color: context.palette.hairline),
                  ),
                  if (_failed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.page,
                        0,
                        AppSpacing.page,
                        AppSpacing.md,
                      ),
                      child: RlNotice(message: strings.shareFailed),
                    ),
                  _Targets(
                    apps: apps,
                    onApp: (ShareApp app) => _share(
                      (PictureSharer sharer, Uint8List png) =>
                          sharer.shareTo(app, png: png, fileName: fileName),
                      to: app.name,
                    ),
                    onMore: (Rect origin) => _share(
                      (PictureSharer sharer, Uint8List png) =>
                          sharer.shareWithMenu(
                            png: png,
                            fileName: fileName,
                            title: content.shareTitle,
                            originRect: origin,
                          ),
                      to: 'menu',
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The tall and the square picture side by side, one centred at a time with
/// the edge of the other showing.
class _Carousel extends StatefulWidget {
  const _Carousel({
    required this.height,
    required this.onChanged,
    required this.builder,
  });

  final double height;
  final ValueChanged<SharePictureShape> onChanged;
  final Widget Function(SharePictureShape shape) builder;

  @override
  State<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<_Carousel> {
  PageController? _controller;

  /// A square as tall as the tall picture would crowd it off the screen.
  static const double _squareScale = 0.75;

  /// The page width is a fraction of the sheet's, and a controller's fraction
  /// is fixed, so turning the phone takes a new one.
  PageController _controllerFor(double fraction) {
    final PageController? current = _controller;
    if (current != null && current.viewportFraction == fraction) return current;
    final PageController next = PageController(
      viewportFraction: fraction,
      initialPage: current != null && current.hasClients
          ? current.page?.round() ?? 0
          : 0,
    );
    if (current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    return _controller = next;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    double heightOf(SharePictureShape shape) => switch (shape) {
      SharePictureShape.tall => widget.height,
      SharePictureShape.square => widget.height * _squareScale,
    };
    double widthOf(SharePictureShape shape) =>
        heightOf(shape) * shape.aspectRatio;
    // Centre to centre, for a gap of AppSpacing.lg between the two.
    final double step =
        (widthOf(SharePictureShape.tall) + widthOf(SharePictureShape.square)) /
            2 +
        AppSpacing.lg;

    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) => PageView(
          controller: _controllerFor(step / box.maxWidth),
          onPageChanged: (int page) =>
              widget.onChanged(SharePictureShape.values[page]),
          children: <Widget>[
            for (final SharePictureShape shape in SharePictureShape.values)
              OverflowBox(
                // Free to be its own size: the square is wider than a page.
                minWidth: 0,
                minHeight: 0,
                maxWidth: double.infinity,
                child: Semantics(
                  image: true,
                  label: switch (shape) {
                    SharePictureShape.tall => strings.sharePictureTall,
                    SharePictureShape.square => strings.sharePictureSquare,
                  },
                  // The corners and edge belong to the preview. What is sent
                  // fills its frame.
                  child: Container(
                    width: widthOf(shape),
                    height: heightOf(shape),
                    clipBehavior: Clip.antiAlias,
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppRadii.xl),
                      ),
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.xl),
                      ),
                      border: Border.all(color: context.palette.hairline),
                    ),
                    child: FittedBox(child: widget.builder(shape)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Backgrounds extends StatelessWidget {
  const _Backgrounds({required this.selected, required this.onSelected});

  final SharePicturePalette selected;
  final ValueChanged<SharePicturePalette> onSelected;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (final SharePicturePalette colors in SharePicturePalette.values)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Semantics(
              selected: colors == selected,
              child: RlPressable(
                semanticLabel: switch (colors) {
                  SharePicturePalette.dark => strings.shareBackgroundDark,
                  SharePicturePalette.blue => strings.shareBackgroundBlue,
                  SharePicturePalette.light => strings.shareBackgroundLight,
                },
                onPressed: () => onSelected(colors),
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.background,
                        border: Border.all(
                          width: 3,
                          color: colors == selected
                              ? palette.accent
                              : palette.hairline,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The apps, then More, four to a row.
class _Targets extends StatelessWidget {
  const _Targets({
    required this.apps,
    required this.onApp,
    required this.onMore,
  });

  final List<ShareApp> apps;
  final ValueChanged<ShareApp> onApp;
  final ValueChanged<Rect> onMore;

  static const int columns = 4;

  /// A button and the gap under it.
  static const double rowExtent = 94;

  static const double _face = 56;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double width = box.maxWidth / columns;
          return SizedBox(
            width: double.infinity,
            child: Wrap(
              // Two or three buttons sit in the middle rather than leaving a
              // hole on the right. A second row lines up under the first.
              alignment: apps.length + 1 < columns
                  ? WrapAlignment.center
                  : WrapAlignment.start,
              runSpacing: AppSpacing.md,
              children: <Widget>[
                for (final ShareApp app in apps)
                  _Target(
                    width: width,
                    label: _label(app, strings),
                    face: RlShareAppMark(app: app, size: _face),
                    onPressed: (_) => onApp(app),
                  ),
                _Target(
                  width: width,
                  label: strings.shareMore,
                  face: Container(
                    width: _face,
                    height: _face,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.quietFill,
                    ),
                    child: RlGlyph(RlGlyphs.more, size: 26, color: palette.ink),
                  ),
                  onPressed: onMore,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _label(ShareApp app, AppStrings strings) => switch (app) {
    ShareApp.messages => strings.shareAppMessages,
    ShareApp.instagram => strings.shareAppInstagram,
    ShareApp.whatsapp => strings.shareAppWhatsapp,
    ShareApp.snapchat => strings.shareAppSnapchat,
    ShareApp.facebook => strings.shareAppFacebook,
    ShareApp.x => strings.shareAppX,
  };
}

class _Target extends StatelessWidget {
  const _Target({
    required this.width,
    required this.label,
    required this.face,
    required this.onPressed,
  });

  final double width;
  final String label;
  final Widget face;

  /// Handed the button's place on screen, which the iPad's share menu points
  /// at.
  final ValueChanged<Rect> onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: RlPressable(
        semanticLabel: label,
        darkenOnPress: false,
        onPressed: () {
          final RenderBox box = context.findRenderObject()! as RenderBox;
          onPressed(box.localToGlobal(Offset.zero) & box.size);
        },
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              face,
              const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.labelSmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: context.palette.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
