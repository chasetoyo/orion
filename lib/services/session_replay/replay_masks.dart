import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:flutter/widgets.dart';

/// Text under this is recorded as dots, and pictures as blank boxes.
///
/// The whole app is under one. A driver's email, name, lap times and maps are
/// everywhere, so what may be read is listed with [ShownInReplay], not what
/// may not.
class HiddenInReplay extends StatelessWidget {
  const HiddenInReplay({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClarityMask(child: child);
}

/// Text under this can be read in a recording. For the app's own words only,
/// such as a button's label.
class ShownInReplay extends StatelessWidget {
  const ShownInReplay({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClarityUnmask(child: child);
}
