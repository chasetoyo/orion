import 'package:flutter/widgets.dart';

/// The operating system's own glass material, where it has one.
///
/// Behind an interface for the same reason as maps and the wakelock: the
/// vendor package is importable only under `services/glass/`, and a widget test
/// must never build a platform view.
///
/// This supplies a surface and nothing else. Labels, glyphs, gestures and
/// semantics stay Flutter's, so a control behaves the same on every phone and
/// only what it is made of changes.
abstract interface class NativeGlass {
  /// Whether this device can draw it. False on Android and on iOS before 26,
  /// where `RlGlass` paints the app's own glass instead.
  bool get isSupported;

  /// The glass itself, filling whatever box it is given. Never call this when
  /// [isSupported] is false: there would be nothing on screen.
  ///
  /// [fill] sits behind the material and gives it a steady colour to work
  /// from, so it does not flip between light and dark as content scrolls by.
  Widget surface({required double cornerRadius, required Color fill});
}
