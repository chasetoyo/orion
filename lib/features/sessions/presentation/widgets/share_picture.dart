import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/share_picture_palette.dart';
import '../../../../core/units/geo_point.dart';
import '../../../../core/units/track_projection.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_logo.dart';
import '../../../tracks/presentation/widgets/track_layout_geometry.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/share_picture_content.dart';
import '../../application/shared_route.dart';
import 'drive_route_mark.dart';

/// The two shapes a picture comes in. [tall] is 9:16, a story or a phone's
/// full screen; [square] is for a message or a feed.
enum SharePictureShape {
  tall(Size(360, 640)),
  square(Size(360, 360));

  const SharePictureShape(this.size);

  /// What the picture is laid out at. It is saved at [pixelRatio] times this.
  final Size size;

  /// 1080 pixels across, the width the apps it goes to show a picture at.
  static const double pixelRatio = 3;

  double get aspectRatio => size.width / size.height;
}

/// A session as a picture to send: where, how quick, and three figures.
///
/// Always laid out at [SharePictureShape.size] with the phone's text size
/// ignored, so what is sent doesn't depend on whose phone sent it. The preview
/// scales the whole thing.
class SharePicture extends StatelessWidget {
  const SharePicture({
    required this.shape,
    required this.colors,
    required this.content,
    this.config,
    this.route,
    super.key,
  });

  final SharePictureShape shape;
  final SharePicturePalette colors;
  final SharePictureContent content;

  /// The layout to draw, for a track session.
  final StoredTrackConfig? config;

  /// The route to draw, for a free drive.
  final SharedRoute? route;

  @override
  Widget build(BuildContext context) {
    final bool tall = shape == SharePictureShape.tall;
    final TextStyle small = TextStyle(
      fontSize: 14,
      height: 1.35,
      color: colors.inkMuted,
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: shape.size.width,
        height: shape.size.height,
        color: colors.background,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              content.title,
              maxLines: tall ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: context.typography.titleLarge?.copyWith(color: colors.ink),
            ),
            if (!tall || content.subtitle.isNotEmpty)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      content.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small,
                    ),
                  ),
                  // Beside the date, not the title: a long track name needs the
                  // whole width.
                  if (!tall) ...<Widget>[
                    const SizedBox(width: AppSpacing.md),
                    _Brand(colors: colors),
                  ],
                ],
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: tall ? AppSpacing.xl : AppSpacing.sm,
                ),
                child: _Outline(config: config, route: route, colors: colors),
              ),
            ),
            if (content.headlineLabel case final String label)
              Text(label, style: small.copyWith(fontWeight: FontWeight.w500)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                content.headline,
                style: AppTypography.numeric(
                  size: tall ? 62 : 54,
                  color: colors.ink,
                  weight: FontWeight.w800,
                ).copyWith(height: 1.1, letterSpacing: -2.4),
              ),
            ),
            if (content.gap case final String gap)
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    gap,
                    style: AppTypography.numeric(
                      size: 17,
                      color: colors.faster,
                    ).copyWith(height: 1.35),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      context.strings.shareVsPreviousBest,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small,
                    ),
                  ),
                ],
              ),
            if (content.figures.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              Divider(height: 1, thickness: 1, color: colors.hairline),
              const SizedBox(height: AppSpacing.md),
              _Figures(figures: content.figures, colors: colors),
            ],
            if (tall) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              _Brand(colors: colors),
            ],
          ],
        ),
      ),
    );
  }
}

/// Whose picture this is. In the muted ink throughout, so it never competes
/// with the lap.
class _Brand extends StatelessWidget {
  const _Brand({required this.colors});

  final SharePicturePalette colors;

  static const double _markSize = 16;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlLogoMark(
          size: _markSize,
          color: colors.inkMuted,
          starColor: colors.inkMuted,
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          // Lowercase, as in [RlWordmark].
          context.strings.appName.toLowerCase(),
          style: TextStyle(
            fontSize: 14,
            height: 1.35,
            fontWeight: FontWeight.w700,
            color: colors.inkMuted,
          ),
        ),
      ],
    );
  }
}

/// The track or the route, or nothing when there is no shape to draw. The ring
/// the app draws for a track nobody has driven means nothing to someone
/// outside it.
class _Outline extends StatelessWidget {
  const _Outline({
    required this.config,
    required this.route,
    required this.colors,
  });

  final StoredTrackConfig? config;
  final SharedRoute? route;
  final SharePicturePalette colors;

  static const double _line = 4;

  @override
  Widget build(BuildContext context) {
    final StoredTrackConfig? layout = config;
    if (layout != null && TrackLayoutGeometry.resolve(layout) != null) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) => TrackLayoutMark(
          config: layout,
          size: box.maxWidth,
          height: box.maxHeight,
          strokeWidth: _line,
          padding: AppSpacing.sm,
          color: colors.line,
          dot: colors.ink,
        ),
      );
    }
    final SharedRoute? drive = route;
    final TrackProjection? projection = drive == null
        ? null
        : TrackProjection.forPoints(drive.positions);
    if (drive == null || projection == null) return const SizedBox.expand();
    return CustomPaint(
      size: Size.infinite,
      painter: DriveRoutePainter(
        points: <Offset>[
          for (final GeoPoint p in drive.positions) projection.project(p),
        ],
        elapsedS: drive.elapsedS,
        maxGapS: drive.maxGapS,
        padding: AppSpacing.sm,
        halo: null,
        line: colors.line,
        lineWidth: _line,
        // No start or end mark: they aren't where the drive started or ended.
        mark: null,
        background: colors.background,
      ),
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.figures, required this.colors});

  final List<(String value, String label)> figures;
  final SharePicturePalette colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        for (final (String value, String label) in figures)
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    value,
                    style: AppTypography.numeric(
                      size: 18,
                      color: colors.ink,
                      weight: FontWeight.w600,
                    ).copyWith(height: 1.2),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.35,
                      color: colors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
