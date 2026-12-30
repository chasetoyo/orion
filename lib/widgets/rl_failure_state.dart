import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/localization/strings_context.dart';
import '../core/result/app_failure.dart';
import '../l10n/generated/app_strings.dart';
import 'rl_empty_state.dart';
import 'rl_glyph.dart';

/// What a screen shows when it could not load, with a way to try again.
///
/// The button stays busy until [onRetry] is over, and for [_shortestRetry] at
/// least: a retry that fails at once would otherwise look like a dead button,
/// and invite a request with every tap.
class RlFailureState extends StatefulWidget {
  const RlFailureState({required this.error, required this.onRetry, super.key});

  /// Anything thrown. One that isn't an [AppFailure] reads as unexplained.
  final Object? error;

  /// A failure is expected to come back as a new [error], so one thrown from
  /// here is only logged.
  final Future<void> Function() onRetry;

  static const Duration _shortestRetry = Duration(seconds: 1);

  @override
  State<RlFailureState> createState() => _RlFailureStateState();
}

class _RlFailureStateState extends State<RlFailureState> {
  Timer? _timer;
  bool _isRetrying = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _retry() async {
    if (_isRetrying) return;
    setState(() => _isRetrying = true);
    final Stopwatch elapsed = Stopwatch()..start();
    try {
      await widget.onRetry();
    } on Object catch (error) {
      debugPrint('Orion: retry failed: $error');
    }
    if (!mounted) return;
    final Duration left = RlFailureState._shortestRetry - elapsed.elapsed;
    _timer = Timer(left.isNegative ? Duration.zero : left, () {
      setState(() => _isRetrying = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppFailure failure = AppFailure.of(widget.error);

    return RlEmptyState(
      glyph: failure is ConnectionFailure
          ? RlGlyphs.cloudOff
          : RlGlyphs.warning,
      title: failure.title(strings),
      message: failure.detail(strings),
      actionLabel: strings.actionTryAgain,
      isActionBusy: _isRetrying,
      onAction: _retry,
    );
  }
}
