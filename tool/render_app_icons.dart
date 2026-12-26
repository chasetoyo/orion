import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orion/core/theme/app_colors.dart';
import 'package:orion/widgets/rl_logo.dart';

/// Draws the iOS app icon set from [RlLogoMark].
///
/// Run with `flutter test tool/render_app_icons.dart` after changing the mark.
void main() {
  testWidgets('renders the iOS app icons', (WidgetTester tester) async {
    const String dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final Map<String, dynamic> contents =
        jsonDecode(File('$dir/Contents.json').readAsStringSync())
            as Map<String, dynamic>;

    for (final dynamic entry in contents['images'] as List<dynamic>) {
      final Map<String, dynamic> image = entry as Map<String, dynamic>;
      final double points = double.parse(
        (image['size'] as String).split('x').first,
      );
      final int scale = int.parse((image['scale'] as String).substring(0, 1));
      final double pixels = points * scale;

      final CustomPaint mark = await _markPaint(tester, pixels * 0.66);
      await tester.runAsync(() async {
        final ui.PictureRecorder recorder = ui.PictureRecorder();
        final Canvas canvas = Canvas(recorder)
          ..drawColor(AppColors.carbon900, BlendMode.src)
          ..translate(pixels * 0.17, pixels * 0.17);
        mark.painter!.paint(canvas, Size.square(pixels * 0.66));
        final ui.Image icon = await recorder.endRecording().toImage(
          pixels.round(),
          pixels.round(),
        );
        final ByteData? rgba = await icon.toByteData();
        File('$dir/${image['filename']}').writeAsBytesSync(
          _opaquePng(rgba!.buffer.asUint8List(), pixels.round()),
        );
      });
    }
  });
}

Future<CustomPaint> _markPaint(WidgetTester tester, double size) async {
  await tester.pumpWidget(
    RlLogoMark(
      size: size,
      color: AppColors.azureBright,
      starColor: AppColors.mist050,
    ),
  );
  return tester.widget<CustomPaint>(find.byType(CustomPaint));
}

/// A square RGB PNG. The engine's own encoder always writes an alpha channel,
/// and the App Store rejects an icon that has one.
Uint8List _opaquePng(Uint8List rgba, int size) {
  final BytesBuilder rows = BytesBuilder();
  for (int y = 0; y < size; y++) {
    rows.addByte(0);
    for (int x = 0; x < size; x++) {
      final int at = (y * size + x) * 4;
      rows.add(<int>[rgba[at], rgba[at + 1], rgba[at + 2]]);
    }
  }
  final ByteData header = ByteData(13)
    ..setUint32(0, size)
    ..setUint32(4, size)
    ..setUint8(8, 8)
    ..setUint8(9, 2);
  return (BytesBuilder()
        ..add(const <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        ..add(_chunk('IHDR', header.buffer.asUint8List()))
        ..add(_chunk('IDAT', zlib.encode(rows.takeBytes())))
        ..add(_chunk('IEND', const <int>[])))
      .takeBytes();
}

Uint8List _chunk(String type, List<int> data) {
  final List<int> body = <int>[...ascii.encode(type), ...data];
  int crc = 0xFFFFFFFF;
  for (final int byte in body) {
    crc ^= byte;
    for (int bit = 0; bit < 8; bit++) {
      crc = crc.isOdd ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  final ByteData length = ByteData(4)..setUint32(0, data.length);
  final ByteData check = ByteData(4)..setUint32(0, crc ^ 0xFFFFFFFF);
  return (BytesBuilder()
        ..add(length.buffer.asUint8List())
        ..add(body)
        ..add(check.buffer.asUint8List()))
      .takeBytes();
}
