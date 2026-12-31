import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_theme.dart';
import 'package:orion/features/sessions/presentation/widgets/race_dash.dart';
import 'package:orion/l10n/generated/app_strings.dart';

/// Where the dash's ink is, measured from a picture of it.
///
/// In a real font: the test font fills its box, and so is never out of line.
void main() {
  const double pixels = 3;

  setUpAll(() async {
    final String fonts =
        Platform.environment['DASH_FONTS'] ??
        '${Platform.environment['FLUTTER_ROOT']}'
            '/bin/cache/artifacts/material_fonts';
    final FontLoader loader = FontLoader('Roboto');
    for (final FileSystemEntity file in Directory(fonts).listSync()) {
      if (RegExp(
        r'(Roboto|Inter)-(Regular|Medium|SemiBold|Bold|ExtraBold|Black)\.(ttf|otf)$',
      ).hasMatch(file.path)) {
        loader.addFont(
          Future<ByteData>.value(
            ByteData.sublistView(File(file.path).readAsBytesSync()),
          ),
        );
      }
    }
    await loader.load();
  });

  /// The lines of ink in [area] of the dash, as the left edge of each and the
  /// foot of its first character, in points.
  Future<List<({double left, double foot})>> linesIn(
    WidgetTester tester,
    Rect area,
  ) async {
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const Key('picture')));
    final Offset origin = boundary.localToGlobal(Offset.zero);
    final (ByteData data, int width) = (await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: pixels);
      final ByteData? data = await image.toByteData();
      final int width = image.width;
      image.dispose();
      return (data!, width);
    }))!;
    bool ink(int x, int y) => data.getUint8((y * width + x) * 4 + 3) > 127;
    final Rect r = area.shift(-origin);
    final int x0 = (r.left * pixels).round();
    final int x1 = (r.right * pixels).round();
    final int y1 = (r.bottom * pixels).round();
    final List<({double left, double foot})> lines =
        <({double left, double foot})>[];
    int? from;
    for (int y = (r.top * pixels).round(); y <= y1; y++) {
      bool any = false;
      if (y < y1) {
        for (int x = x0; x < x1 && !any; x++) {
          any = ink(x, y);
        }
      }
      if (any) {
        from ??= y;
      } else if (from case final int top) {
        from = null;
        int left = x1;
        for (int j = top; j < y; j++) {
          for (int x = x0; x < left; x++) {
            if (ink(x, j)) left = x;
          }
        }
        int foot = top;
        for (int j = top; j < y; j++) {
          for (int x = left; x < left + (y - top) * 0.7; x++) {
            if (ink(x, j)) foot = j + 1;
          }
        }
        lines.add((left: left / pixels, foot: foot / pixels));
      }
    }
    return lines;
  }

  Future<void> show(
    WidgetTester tester, {
    required double height,
    required String speed,
    required String revs,
    String? otherSpeed,
    String? otherRevs,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
        home: Material(
          type: MaterialType.transparency,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 370,
              height: height,
              child: RepaintBoundary(
                key: const Key('picture'),
                child: RaceDash(
                  speed: (
                    value: speed,
                    other: otherSpeed,
                    unit: 'mph',
                    widest: '119',
                  ),
                  revs: (
                    reading: (
                      value: revs,
                      other: otherRevs,
                      unit: 'rpm',
                      widest: '7,079',
                    ),
                    bars: const RevBars(at: 5000, top: 7079),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // The characters are measured once, off the frame.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }

  for (final double height in <double>[108, 131, 147, 164]) {
    testWidgets('figures line up in a dash $height tall', (
      WidgetTester tester,
    ) async {
      for (final (String speed, String other) in const <(String, String)>[
        ('39', '36'),
        ('108', '97'),
        ('71', '108'),
        ('44', '14'),
      ]) {
        for (final bool comparing in <bool>[true, false]) {
          await show(
            tester,
            height: height,
            speed: speed,
            otherSpeed: comparing ? other : null,
            // A flat foot, to compare with the speed's.
            revs: '4440',
            otherRevs: comparing ? '1154' : null,
          );
          final Rect speedBox = tester.getRect(find.byKey(RaceDash.speedKey));
          final Rect revsBox = tester.getRect(find.byKey(RaceDash.revsKey));
          final List<({double left, double foot})> a = await linesIn(
            tester,
            speedBox,
          );
          final List<({double left, double foot})> b = await linesIn(
            tester,
            revsBox,
          );
          final String reason = '$speed over ${comparing ? other : 'mph'}';
          // The unit is a line of its own, under one figure or both.
          expect(a, hasLength(comparing ? 3 : 2), reason: reason);
          expect(b, hasLength(comparing ? 3 : 2), reason: reason);
          for (final (Rect box, List<({double left, double foot})> lines)
              in <(Rect, List<({double left, double foot})>)>[
                (speedBox, a),
                (revsBox, b),
              ]) {
            for (final ({double left, double foot}) line in lines) {
              expect(line.left, closeTo(box.left, 0.4), reason: reason);
            }
          }
          if (speed == '44') {
            expect(a.first.foot, closeTo(b.first.foot, 0.4), reason: reason);
          }
        }
      }
    });
  }
}
