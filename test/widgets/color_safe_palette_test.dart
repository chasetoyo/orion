import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance() + 0.05;
  final double y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('colorblind-friendly type and timer fills stay readable', () {
    for (final AppPalette palette in <AppPalette>[
      AppPalette.light(colorSafe: true),
      AppPalette.dark(colorSafe: true),
    ]) {
      for (final Color type in <Color>[
        palette.success,
        palette.danger,
        palette.best,
      ]) {
        expect(_contrast(type, palette.surface), greaterThanOrEqualTo(4.5));
      }
      for (final Color fill in <Color>[
        palette.timerAhead,
        palette.timerBehind,
        palette.timerBest,
      ]) {
        expect(_contrast(palette.onTimer, fill), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('light mode is easy on the eyes and still readable', () {
    final AppPalette light = AppPalette.light();
    for (final Color background in <Color>[
      light.canvas,
      light.surface,
      light.surfaceRaised,
    ]) {
      expect(background, isNot(AppColors.white));
      for (final Color type in <Color>[
        light.ink,
        light.inkMuted,
        light.inkFaint,
        light.accent,
      ]) {
        expect(_contrast(type, background), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('the standard colors are unchanged by default', () {
    expect(AppPalette.light().success, AppColors.deltaFaster);
    expect(AppPalette.dark().danger, AppColors.deltaSlower);
    expect(AppPalette.dark().dataNeutral, AppPalette.dark().accent);
  });
}
