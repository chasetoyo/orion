import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../services/glass/native_glass.dart';

/// Which glass the [RlGlass] widgets below this point are made of.
///
/// `OrionApp` puts one at the root carrying the system's material. With none
/// above it, or on a device without the material, [RlGlass] paints its own —
/// which is also what every widget test gets.
class RlGlassScope extends InheritedWidget {
  const RlGlassScope({required this.native, required super.child, super.key})
    : _onNativeGlass = false;

  /// Everything below paints its own glass, whatever the device can do.
  const RlGlassScope.painted({required super.child, super.key})
    : native = null,
      _onNativeGlass = false;

  const RlGlassScope._onNativeGlass({required super.child})
    : native = null,
      _onNativeGlass = true;

  final NativeGlass? native;

  /// Whether the content below is already resting on native glass.
  final bool _onNativeGlass;

  /// The system material in force here, if any.
  static NativeGlass? nativeOf(BuildContext context) =>
      _maybeOf(context)?.native;

  static RlGlassScope? _maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RlGlassScope>();

  @override
  bool updateShouldNotify(RlGlassScope oldWidget) =>
      oldWidget.native != native || oldWidget._onNativeGlass != _onNativeGlass;
}

/// Floating chrome: the tab bar, round header buttons, the search pill.
///
/// The one place the app blurs what is behind it. Chrome that floats over a
/// scrolling list has to stay legible over whatever passes under it, and a
/// solid fill would read as a hole cut in the content rather than as a
/// control resting on it. Cards, rows and sheets of content stay solid.
///
/// On iOS 26 and later the surface is Apple's Liquid Glass, by way of
/// [NativeGlass]. Android and older iOS get the blur painted here. Sheets are
/// always painted: they resize, drag and scroll, which a native view embedded
/// in Flutter does poorly.
class RlGlass extends StatefulWidget {
  const RlGlass({
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadii.pill)),
    this.sheet = false,
    this.shadow = true,
    super.key,
  });

  final Widget child;

  /// Native glass takes one radius for all four corners, from the top left.
  final BorderRadius borderRadius;

  /// Denser fill and an upward shadow, for a bottom sheet.
  final bool sheet;

  /// Painted glass only. The system's material casts its own.
  final bool shadow;

  @override
  State<RlGlass> createState() => _RlGlassState();
}

class _RlGlassState extends State<RlGlass> {
  /// Keeps the content's state when the surface under it changes kind, as it
  /// does each time the drawer opens. Without it a search field would drop its
  /// text cursor and the tab pill would restart its slide.
  final GlobalKey _contentKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final RlGlassScope? scope = RlGlassScope._maybeOf(context);
    final NativeGlass? native = scope?.native;
    final Widget content = KeyedSubtree(key: _contentKey, child: widget.child);

    if (scope?._onNativeGlass ?? false) {
      return _FlatGlass(borderRadius: widget.borderRadius, child: content);
    }
    if (native != null && native.isSupported && !widget.sheet) {
      return _NativeGlass(
        native: native,
        borderRadius: widget.borderRadius,
        child: content,
      );
    }
    return _PaintedGlass(
      borderRadius: widget.borderRadius,
      sheet: widget.sheet,
      shadow: widget.shadow,
      // Glass does not stack on glass, so controls in a sheet match the sheet.
      child: widget.sheet ? RlGlassScope.painted(child: content) : content,
    );
  }
}

/// The system's material with Flutter content laid over it.
class _NativeGlass extends StatelessWidget {
  const _NativeGlass({
    required this.native,
    required this.borderRadius,
    required this.child,
  });

  final NativeGlass native;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      // Content gets the constraints it would have had on painted glass.
      fit: StackFit.passthrough,
      children: <Widget>[
        Positioned.fill(
          // The material is decoration. Left in, a screen reader would stop
          // on it as an unnamed element beside every button.
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: native.surface(
                cornerRadius: borderRadius.topLeft.x,
                fill: context.palette.nativeGlassFill,
              ),
            ),
          ),
        ),
        RlGlassScope._onNativeGlass(child: child),
      ],
    );
  }
}

/// Glass resting on native glass: the thumb of a segmented control.
///
/// A fill and a rim, with no second blur. Blurring a native view from inside
/// Flutter is costly, and there is nothing behind the thumb but the track.
class _FlatGlass extends StatelessWidget {
  const _FlatGlass({required this.borderRadius, required this.child});

  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return CustomPaint(
      foregroundPainter: _RimPainter(
        borderRadius: borderRadius,
        rim: palette.glassRim,
        highlight: palette.glassHighlight,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.selectedWash,
          borderRadius: borderRadius,
        ),
        child: child,
      ),
    );
  }
}

/// The app's own glass, for devices without the system's.
class _PaintedGlass extends StatelessWidget {
  const _PaintedGlass({
    required this.borderRadius,
    required this.sheet,
    required this.shadow,
    required this.child,
  });

  final BorderRadius borderRadius;
  final bool sheet;
  final bool shadow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow
            ? <BoxShadow>[
                BoxShadow(
                  color: palette.glassShadow,
                  blurRadius: sheet ? 40 : 28,
                  offset: Offset(0, sheet ? -12 : 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: sheet ? 30 : 22,
            sigmaY: sheet ? 30 : 22,
          ),
          child: CustomPaint(
            foregroundPainter: _RimPainter(
              borderRadius: borderRadius,
              rim: palette.glassRim,
              highlight: palette.glassHighlight,
            ),
            child: ColoredBox(
              color: sheet ? palette.sheetFill : palette.glassFill,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The 1px inner edge, brighter along the top where light would catch it.
class _RimPainter extends CustomPainter {
  const _RimPainter({
    required this.borderRadius,
    required this.rim,
    required this.highlight,
  });

  final BorderRadius borderRadius;
  final Color rim;
  final Color highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect outer = borderRadius.toRRect(Offset.zero & size).deflate(0.5);
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = rim,
    );
    // Only the top few points carry the highlight; it fades out before the
    // corners turn downward so the sides keep the plain rim.
    final double fade = (12 / size.height).clamp(0.0, 1.0);
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[highlight, highlight.withValues(alpha: 0)],
          stops: <double>[0, fade],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_RimPainter oldDelegate) =>
      oldDelegate.rim != rim ||
      oldDelegate.highlight != highlight ||
      oldDelegate.borderRadius != borderRadius;
}
