import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';

/// The lap-playback timeline.
///
/// A raw [GestureDetector], not Material's [Slider] — a `Slider` drags in
/// Material 3's thumb/track/overlay theming, exactly the stock-Flutter look
/// the house rules forbid. This is the first widget in the codebase to need a
/// horizontal drag gesture; `RlSpinner`'s vertical wheel is the closest
/// precedent for the haptic feel, not the gesture itself.
///
/// **Controlled**, not self-owned: [progress] comes from the caller (the
/// playback controller), so programmatic auto-play and a manual scrub both
/// flow through the same value rather than fighting over two sources of
/// truth.
class RlScrubber extends StatelessWidget {
  const RlScrubber({
    required this.progress,
    required this.onScrubStart,
    required this.onScrub,
    required this.onScrubEnd,
    this.semanticLabel,
    super.key,
  });

  /// 0.0 at the start of the lap, 1.0 at the end.
  final double progress;

  /// Fired once when the user first touches the track — the caller's cue to
  /// pause automatic playback.
  final VoidCallback onScrubStart;

  /// Fired continuously while dragging, with the new fraction.
  final ValueChanged<double> onScrub;

  /// Fired on release — the caller's cue to resume.
  final VoidCallback onScrubEnd;

  final String? semanticLabel;

  static const double _trackHeight = 4;
  static const double _thumbDiameter = 16;

  /// Taller than the visible track so a finger doesn't have to land on a
  /// 4px line.
  static const double _touchHeight = 36;

  double _fractionForDx(double dx, double width) {
    if (width <= 0) return 0;
    return dx.clamp(0, width) / width;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double clamped = progress.clamp(0, 1);

    return Semantics(
      label: semanticLabel,
      slider: true,
      value: '${(clamped * 100).round()}%',
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;

          void handleStart(DragStartDetails details) {
            unawaited(HapticFeedback.selectionClick());
            onScrubStart();
            onScrub(_fractionForDx(details.localPosition.dx, width));
          }

          void handleUpdate(DragUpdateDetails details) {
            onScrub(_fractionForDx(details.localPosition.dx, width));
          }

          void handleEnd(DragEndDetails details) {
            unawaited(HapticFeedback.selectionClick());
            onScrubEnd();
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: handleStart,
            onHorizontalDragUpdate: handleUpdate,
            onHorizontalDragEnd: handleEnd,
            child: SizedBox(
              height: _touchHeight,
              width: double.infinity,
              child: Stack(
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    height: _trackHeight,
                    decoration: BoxDecoration(
                      color: palette.hairline,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(_trackHeight / 2),
                      ),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: clamped,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: _trackHeight,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(_trackHeight / 2),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (width - _thumbDiameter) * clamped,
                    child: Container(
                      width: _thumbDiameter,
                      height: _thumbDiameter,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.accent,
                        border: Border.all(color: palette.surface, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
