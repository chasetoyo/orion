import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'liquid_native_glass.dart';
import 'native_glass.dart';

/// **The swap point.** `OrionApp` hands this to every `RlGlass` below it
/// through an `RlGlassScope`.
final Provider<NativeGlass> nativeGlassProvider = Provider<NativeGlass>(
  (Ref ref) => const LiquidNativeGlass(),
  name: 'nativeGlass',
);
