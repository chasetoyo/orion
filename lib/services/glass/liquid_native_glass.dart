import 'package:flutter/widgets.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

import 'native_glass.dart';

/// [NativeGlass] backed by `package:native_liquid_glass`.
///
/// The only file in the app allowed to import it.
class LiquidNativeGlass implements NativeGlass {
  const LiquidNativeGlass();

  /// The package draws nothing at all on Android — an empty box, not a
  /// lookalike — so this check is what keeps the tab bar on screen there.
  @override
  bool get isSupported => NativeLiquidGlassUtils.supportsLiquidGlass;

  @override
  Widget surface({required double cornerRadius, required Color fill}) {
    return LiquidGlassContainer(
      config: LiquidGlassConfig(
        cornerRadius: cornerRadius,
        backgroundColor: fill,
      ),
      // The package loosens its child's constraints, which would collapse a
      // row that expects to fill the bar. RlGlass lays its content over this
      // surface itself and asks the package for the material alone.
      child: const SizedBox.expand(),
    );
  }
}
