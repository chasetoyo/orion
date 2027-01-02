import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import 'rl_pressable.dart';

/// A circular profile photo.
///
/// Takes a file on this device, because the photo needs a sign-in to download:
/// `localProfilePhotoProvider` does that. Without one, it falls back to the
/// initial on a tinted disc.
class RlAvatar extends StatelessWidget {
  const RlAvatar({
    required this.diameter,
    this.path,
    this.bytes,
    this.fallbackLabel,
    this.onTap,
    this.isBusy = false,
    super.key,
  });

  final double diameter;

  final String? path;

  /// The photo itself, for another driver's: theirs is never kept on the phone.
  final Uint8List? bytes;

  /// The first character becomes the placeholder.
  final String? fallbackLabel;

  /// Non-null adds a camera badge and makes the whole thing tappable.
  final VoidCallback? onTap;

  final bool isBusy;

  bool get _isEditable => onTap != null;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    final Widget avatar = Container(
      width: diameter,
      height: diameter,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.accentWash,
      ),
      child: _content(context, palette),
    );

    if (!_isEditable) return avatar;

    return RlPressable(
      onPressed: isBusy ? null : onTap,
      scale: 0.96,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          avatar,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: diameter * 0.30,
              height: diameter * 0.30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.accent,
                border: Border.all(color: palette.canvas, width: 2),
              ),
              child: Icon(
                Icons.photo_camera_rounded,
                size: diameter * 0.15,
                color: palette.onAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, AppPalette palette) {
    if (isBusy) {
      return Center(
        child: SizedBox.square(
          dimension: diameter * 0.25,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: palette.accent,
          ),
        ),
      );
    }

    final String? path = this.path;
    if (path != null) {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        width: diameter,
        height: diameter,
        // A file deleted out from under us shouldn't blank the screen.
        errorBuilder: (_, _, _) => _initial(context, palette),
      );
    }

    final Uint8List? bytes = this.bytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: diameter,
        height: diameter,
        errorBuilder: (_, _, _) => _initial(context, palette),
      );
    }

    return _initial(context, palette);
  }

  Widget _initial(BuildContext context, AppPalette palette) {
    return Center(
      child: Text(
        initials(fallbackLabel),
        style: TextStyle(
          fontSize: diameter * 0.34,
          height: 1,
          fontWeight: FontWeight.w700,
          color: palette.accent,
        ),
      ),
    );
  }

  /// First and last initials of a name — "Chase Toyo" is CT — or the first
  /// letter of a single word or an email address.
  static String initials(String? label) {
    final String trimmed = label?.trim() ?? '';
    if (trimmed.isEmpty) return '—';
    final String head = trimmed.contains('@')
        ? trimmed.substring(0, trimmed.indexOf('@'))
        : trimmed;
    final List<String> words = head
        .split(RegExp(r'\s+'))
        .where((String w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return trimmed.characters.first.toUpperCase();
    final String first = words.first.characters.first;
    final String last = words.length > 1 ? words.last.characters.first : '';
    return (first + last).toUpperCase();
  }
}
