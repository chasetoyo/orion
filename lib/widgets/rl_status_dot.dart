import 'package:material_ui/material_ui.dart';

/// The smallest possible statement about a link: a filled dot in the tone of
/// whatever it describes.
///
/// Breathes while [pulsing], and stops the moment the state settles — a dot
/// that keeps animating on a connected device is a ticker left running on a
/// phone in a cradle, and a `pumpAndSettle` that never returns.
class RlStatusDot extends StatefulWidget {
  const RlStatusDot({
    required this.color,
    this.size = 7,
    this.pulsing = false,
    super.key,
  });

  final Color color;
  final double size;
  final bool pulsing;

  @override
  State<RlStatusDot> createState() => _RlStatusDotState();
}

class _RlStatusDotState extends State<RlStatusDot>
    with SingleTickerProviderStateMixin {
  // Matches `DeviceLinkPill` and `ReadyTile`: slow enough to read as breathing
  // rather than blinking, because waiting for Bluetooth is not an alarm.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(RlStatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// No `MediaQuery` read here — that needs an inherited lookup, which cannot
  /// run from `initState`. Whether to actually animate is decided in `build`.
  void _sync() {
    if (widget.pulsing && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.pulsing && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget dot = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );

    // Reduced motion drops the breathing rather than shortening it: a faster
    // blink is the thing the setting exists to avoid.
    if (!widget.pulsing || MediaQuery.disableAnimationsOf(context)) return dot;

    return FadeTransition(
      opacity: _pulse.drive(Tween<double>(begin: 1, end: 0.3)),
      child: dot,
    );
  }
}
