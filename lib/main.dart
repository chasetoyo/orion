import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'bootstrap.dart';

Future<void> main() async {
  final List<Override> overrides = await bootstrap();
  runApp(ProviderScope(overrides: overrides, child: const RaceLineApp()));
}
