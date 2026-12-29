import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/auth/auth_providers.dart';
import '../auth/application/account_check.dart';
import 'splash_screen.dart';

/// Covers the app with the splash until the session is known, once per launch.
///
/// Over the app rather than in place of it: the first screen builds and loads
/// underneath while the logo plays, so the run costs less waiting than it looks
/// like, and there is something finished to open onto. It decides nothing about
/// who is signed in — that is still the auth gate's alone.
class SplashOverlay extends ConsumerStatefulWidget {
  const SplashOverlay({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends ConsumerState<SplashOverlay> {
  bool _finished = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (!_finished)
          SplashScreen(
            ready:
                !ref.watch(authStateProvider).isLoading &&
                !ref.watch(accountCheckProvider).isLoading,
            onFinished: () => setState(() => _finished = true),
          ),
      ],
    );
  }
}
