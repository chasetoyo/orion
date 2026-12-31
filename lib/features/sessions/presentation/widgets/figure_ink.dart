import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// How far from its left edge a character's ink starts, as a share of the font
/// size.
///
/// Every character has some blank to its left that grows with its size, and a 1
/// as wide as the other digits has the most. Large figures over small ones look
/// out of line without taking it off. The phone's own font can't be read, so
/// this draws the characters once and looks.
abstract final class FigureInk {
  /// The digits, and what the dash's units start with.
  static const String _characters = '0123456789kmr';

  static const double size = 100;
  static const int _cell = 160;

  /// Room for ink that starts left of its own edge.
  static const int _lead = 30;

  static final Map<TextStyle, Map<String, double>> _known =
      <TextStyle, Map<String, double>>{};
  static final Map<TextStyle, Future<void>> _measuring =
      <TextStyle, Future<void>>{};

  /// For [style] at [size]. Zero until it has been measured.
  static double before(String text, TextStyle style) =>
      text.isEmpty ? 0 : _known[_keyOf(style)]?[text.substring(0, 1)] ?? 0;

  static bool knows(TextStyle style) => _known.containsKey(_keyOf(style));

  static Future<void> measure(TextStyle style) {
    final TextStyle key = _keyOf(style);
    return _measuring[key] ??= _measure(key);
  }

  /// What decides the shape of a character, and nothing else.
  static TextStyle _keyOf(TextStyle style) => TextStyle(
    inherit: false,
    color: const Color(0xFF000000),
    fontSize: size,
    height: 1,
    fontFamily: style.fontFamily,
    fontFamilyFallback: style.fontFamilyFallback,
    fontWeight: style.fontWeight,
    fontFeatures: style.fontFeatures,
    // Half of it goes in front of the character. So it is for text laid out at
    // [size].
    letterSpacing: style.letterSpacing,
    textBaseline: TextBaseline.alphabetic,
  );

  static Future<void> _measure(TextStyle style) async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    for (int i = 0; i < _characters.length; i++) {
      TextPainter(
          text: TextSpan(text: _characters[i], style: style),
          textDirection: TextDirection.ltr,
        )
        ..layout()
        ..paint(canvas, Offset(i * _cell + _lead.toDouble(), _lead.toDouble()))
        ..dispose();
    }
    final ui.Picture picture = recorder.endRecording();
    final int width = _cell * _characters.length;
    final ui.Image image = await picture.toImage(width, _cell);
    picture.dispose();
    final ByteData? pixels = await image.toByteData();
    image.dispose();
    if (pixels == null) return;
    _known[style] = <String, double>{
      for (int i = 0; i < _characters.length; i++)
        _characters[i]: _inkStart(pixels, width, i * _cell),
    };
  }

  static double _inkStart(ByteData pixels, int width, int from) {
    for (int x = 0; x < _cell; x++) {
      int alpha = 0;
      for (int y = 0; y < _cell; y++) {
        alpha = math.max(
          alpha,
          pixels.getUint8((y * width + from + x) * 4 + 3),
        );
      }
      // A part-covered column says how far into it the ink starts.
      if (alpha > 24) return (x + 1 - alpha / 255 - _lead) / size;
    }
    return 0;
  }
}
