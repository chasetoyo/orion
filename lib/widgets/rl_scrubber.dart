import 'package:material_ui/material_ui.dart';

import '../core/theme/app_haptics.dart';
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
///
/// A swipe moves the thumb by as far as the finger goes, either way and from
/// anywhere along the bar. Jumping to the finger first made a swipe back from
/// ahead of the thumb go forwards. A tap is what jumps.
class RlScrubber extends StatefulWidget {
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

  @override
  State<RlScrubber> createState() => _RlScrubberState();
}

class _RlScrubberState extends State<RlScrubber> {
  /// Where a swipe has taken the thumb, held at both ends so that turning back
  /// answers at once.
  double _swiped = 0;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double clamped = widget.progress.clamp(0, 1);

    return Semantics(
      label: widget.semanticLabel,
      slider: true,
      value: '${(clamped * 100).round()}%',
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;

          final double travel = width - RlScrubber._thumbDiameter;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (TapUpDetails d) {
              if (travel <= 0) return;
              AppHaptics.selection();
              widget.onScrubStart();
              widget.onScrub(
                ((d.localPosition.dx - RlScrubber._thumbDiameter / 2) / travel)
                    .clamp(0, 1),
              );
              widget.onScrubEnd();
            },
            onHorizontalDragStart: (_) {
              AppHaptics.selection();
              _swiped = clamped;
              widget.onScrubStart();
            },
            onHorizontalDragUpdate: (DragUpdateDetails d) {
              if (travel <= 0) return;
              _swiped = (_swiped + d.delta.dx / travel).clamp(0, 1);
              widget.onScrub(_swiped);
            },
            onHorizontalDragEnd: (_) {
              AppHaptics.selection();
              widget.onScrubEnd();
            },
            child: SizedBox(
              height: RlScrubber._touchHeight,
              width: double.infinity,
              child: Stack(
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    height: RlScrubber._trackHeight,
                    decoration: BoxDecoration(
                      color: palette.hairline,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(RlScrubber._trackHeight / 2),
                      ),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: clamped,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: RlScrubber._trackHeight,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(RlScrubber._trackHeight / 2),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: travel * clamped,
                    child: Container(
                      width: RlScrubber._thumbDiameter,
                      height: RlScrubber._thumbDiameter,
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
