import 'package:flutter/material.dart';

/// The raw palette.
///
/// Nothing outside this file names a hex value. Widgets read colours through
/// [AppPalette], which is attached to [ThemeData.extensions] and resolved with
/// `Theme.of(context).palette`.
abstract final class AppColors {
  // Brand — ember orange. Motorsport, and deliberately distinct from the
  // green/red/purple reserved for lap deltas.
  static const Color ember = Color(0xFFE8501C);
  static const Color emberBright = Color(0xFFFF6A3D);
  static const Color emberDeep = Color(0xFFB83A11);

  // Neutrals — warm graphite rather than pure grey, so surfaces read as
  // paper/asphalt instead of default Material.
  static const Color asphalt900 = Color(0xFF0D0E10);
  static const Color asphalt800 = Color(0xFF141619);
  static const Color asphalt700 = Color(0xFF1C1F23);
  static const Color asphalt600 = Color(0xFF2A2E34);
  static const Color asphalt500 = Color(0xFF3D434B);
  static const Color asphalt400 = Color(0xFF6B7280);
  static const Color paper100 = Color(0xFFF6F5F2);
  static const Color paper050 = Color(0xFFFCFBF9);
  static const Color paper200 = Color(0xFFE7E5E0);
  static const Color paper300 = Color(0xFFD3D0C9);
  static const Color white = Color(0xFFFFFFFF);

  // Delta semantics, fixed by the product spec: green faster, red slower,
  // purple session best. Identical in both themes so muscle memory holds.
  static const Color deltaFaster = Color(0xFF23A971);
  static const Color deltaSlower = Color(0xFFD64545);
  static const Color deltaBest = Color(0xFF8B5CF6);

  static const Color warning = Color(0xFFD98324);

  // Session score band, deliberately shifted off the delta hues above —
  // teal rather than pure green, coral rather than pure red — so a score
  // chip never reads as a lap-time delta at a glance. Also identical in both
  // themes; a score means the same thing regardless of brightness.
  static const Color scoreHigh = Color(0xFF0EA5A5);
  static const Color scoreMid = Color(0xFFD9A72C);
  static const Color scoreLow = Color(0xFFE0553D);

  // Device link state. Off the delta hues for the same reason the score band
  // is: a connected device is not a fast lap, and a card sitting in a list
  // should not flash the same green that means "you gained time". [linkDown]
  // is a muted slate rather than a red — a device that simply isn't connected
  // is an idle state, not a fault.
  static const Color linkUp = Color(0xFF3B9E82);
  static const Color linkPending = Color(0xFFC08A2E);
  static const Color linkDown = Color(0xFF8A9299);

  // Playback trace colours, assigned to selected channels in order so a
  // channel keeps one colour across its line, its axis labels and its
  // readout.
  //
  // Deliberately clear of the delta hues. These appear on the playback screen
  // *beside* the mini-sector strip, where green already means "faster" and red
  // "slower" — a throttle trace in that same green would be read as a lap
  // time. Blue, amber, violet, teal, coral and slate instead: six is more
  // than a phone-width chart can carry legibly, so the list running out is a
  // signal rather than a limitation.
  static const List<Color> channelSeries = <Color>[
    Color(0xFF3D7DD8),
    Color(0xFFD98B2B),
    Color(0xFF8B5CD6),
    Color(0xFF1FA2A2),
    Color(0xFFD9645C),
    Color(0xFF6B7A8F),
  ];

  // The map line's ramp when a channel paints it. Cool for the low end of the
  // channel's own range, hot for the high — again off the delta hues, because
  // the same screen colours mini-sectors green and red for time.
  static const Color channelRampCool = Color(0xFF2B4C8C);
  static const Color channelRampHot = Color(0xFFE8A33D);

  // Full-bleed variants of the delta hues above, for the stopwatch
  // background. The same signal — ahead, behind, session best — just deeper,
  // because [deltaFaster]/[deltaSlower]/[deltaBest] are calibrated as mid-tone
  // text colours on a light or dark surface, not as a fill white digits sit on
  // top of; used directly, the mid-tone reads as barely more than 2.5:1
  // contrast against white.
  static const Color timerAhead = Color(0xFF1E7D4B);
  static const Color timerBehind = Color(0xFFB23B33);
  static const Color timerBest = Color(0xFF6D28D9);

  // Neutral fill for the stopwatch before there's anything to compare
  // against — the out-lap, or a first lap with no reference yet.
  static const Color timerNeutral = Color(0xFF2A2E34);
}

/// Semantic colours resolved per brightness.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.accent,
    required this.onAccent,
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.hairline,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.danger,
    required this.success,
    required this.best,
    required this.warning,
    required this.scoreHigh,
    required this.scoreMid,
    required this.scoreLow,
    required this.linkUp,
    required this.linkPending,
    required this.linkDown,
    required this.channelSeries,
    required this.channelRampCool,
    required this.channelRampHot,
    required this.timerAhead,
    required this.timerBehind,
    required this.timerBest,
    required this.timerNeutral,
    required this.onTimer,
  });

  factory AppPalette.light() => const AppPalette(
    brightness: Brightness.light,
    accent: AppColors.ember,
    onAccent: AppColors.white,
    canvas: AppColors.paper100,
    surface: AppColors.paper050,
    surfaceRaised: AppColors.white,
    hairline: AppColors.paper200,
    ink: AppColors.asphalt900,
    inkMuted: AppColors.asphalt500,
    inkFaint: AppColors.asphalt400,
    danger: AppColors.deltaSlower,
    success: AppColors.deltaFaster,
    best: AppColors.deltaBest,
    warning: AppColors.warning,
    scoreHigh: AppColors.scoreHigh,
    scoreMid: AppColors.scoreMid,
    scoreLow: AppColors.scoreLow,
    linkUp: AppColors.linkUp,
    linkPending: AppColors.linkPending,
    linkDown: AppColors.linkDown,
    channelSeries: AppColors.channelSeries,
    channelRampCool: AppColors.channelRampCool,
    channelRampHot: AppColors.channelRampHot,
    timerAhead: AppColors.timerAhead,
    timerBehind: AppColors.timerBehind,
    timerBest: AppColors.timerBest,
    timerNeutral: AppColors.timerNeutral,
    onTimer: AppColors.white,
  );

  factory AppPalette.dark() => const AppPalette(
    brightness: Brightness.dark,
    accent: AppColors.emberBright,
    onAccent: AppColors.asphalt900,
    canvas: AppColors.asphalt900,
    surface: AppColors.asphalt800,
    surfaceRaised: AppColors.asphalt700,
    hairline: AppColors.asphalt600,
    ink: AppColors.paper050,
    inkMuted: AppColors.paper300,
    inkFaint: AppColors.asphalt400,
    danger: AppColors.deltaSlower,
    success: AppColors.deltaFaster,
    best: AppColors.deltaBest,
    warning: AppColors.warning,
    scoreHigh: AppColors.scoreHigh,
    scoreMid: AppColors.scoreMid,
    scoreLow: AppColors.scoreLow,
    linkUp: AppColors.linkUp,
    linkPending: AppColors.linkPending,
    linkDown: AppColors.linkDown,
    channelSeries: AppColors.channelSeries,
    channelRampCool: AppColors.channelRampCool,
    channelRampHot: AppColors.channelRampHot,
    timerAhead: AppColors.timerAhead,
    timerBehind: AppColors.timerBehind,
    timerBest: AppColors.timerBest,
    timerNeutral: AppColors.timerNeutral,
    onTimer: AppColors.white,
  );

  final Brightness brightness;

  /// Brand accent — CTAs, active tab, focus rings.
  final Color accent;
  final Color onAccent;

  /// Page background.
  final Color canvas;

  /// Card and sheet background.
  final Color surface;

  /// One step above [surface]: nested cards, sheet handles, input fills.
  final Color surfaceRaised;

  /// 1px dividers and input borders.
  final Color hairline;

  /// Primary, secondary and tertiary text.
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;

  final Color danger;
  final Color success;
  final Color best;
  final Color warning;

  /// Session score band — `RlScoreChip`, the rating radar. Deliberately
  /// separate from [success]/[danger]/[best]: those are reserved for lap
  /// deltas by the product spec, and a score is a different kind of judgment.
  final Color scoreHigh;
  final Color scoreMid;
  final Color scoreLow;

  /// Device link state. Not the delta hues — see [AppColors.linkUp].
  final Color linkUp;
  final Color linkPending;
  final Color linkDown;

  /// Playback trace colours, taken in order. A channel keeps its colour across
  /// the graph line, the axis labels and the readout, so the eye can follow
  /// one trace without a legend.
  final List<Color> channelSeries;

  /// The two stops the map line lerps between when a channel paints it.
  final Color channelRampCool;
  final Color channelRampHot;

  /// Full-screen stopwatch fills. Same meaning as [success]/[danger]/[best] —
  /// ahead, behind, session best — deepened for a background rather than
  /// text, and [timerNeutral] for before there's a lap to compare against.
  final Color timerAhead;
  final Color timerBehind;
  final Color timerBest;
  final Color timerNeutral;

  /// Text and icon colour atop any of the four timer fills above. One slot
  /// because all four are dark and saturated enough for the same white to sit
  /// on top of every one of them.
  final Color onTimer;

  bool get isDark => brightness == Brightness.dark;

  @override
  AppPalette copyWith({
    Brightness? brightness,
    Color? accent,
    Color? onAccent,
    Color? canvas,
    Color? surface,
    Color? surfaceRaised,
    Color? hairline,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? danger,
    Color? success,
    Color? best,
    Color? warning,
    Color? scoreHigh,
    Color? scoreMid,
    Color? scoreLow,
    Color? linkUp,
    Color? linkPending,
    Color? linkDown,
    List<Color>? channelSeries,
    Color? channelRampCool,
    Color? channelRampHot,
    Color? timerAhead,
    Color? timerBehind,
    Color? timerBest,
    Color? timerNeutral,
    Color? onTimer,
  }) {
    return AppPalette(
      brightness: brightness ?? this.brightness,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      hairline: hairline ?? this.hairline,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkFaint: inkFaint ?? this.inkFaint,
      danger: danger ?? this.danger,
      success: success ?? this.success,
      best: best ?? this.best,
      warning: warning ?? this.warning,
      scoreHigh: scoreHigh ?? this.scoreHigh,
      scoreMid: scoreMid ?? this.scoreMid,
      scoreLow: scoreLow ?? this.scoreLow,
      linkUp: linkUp ?? this.linkUp,
      linkPending: linkPending ?? this.linkPending,
      linkDown: linkDown ?? this.linkDown,
      channelSeries: channelSeries ?? this.channelSeries,
      channelRampCool: channelRampCool ?? this.channelRampCool,
      channelRampHot: channelRampHot ?? this.channelRampHot,
      timerAhead: timerAhead ?? this.timerAhead,
      timerBehind: timerBehind ?? this.timerBehind,
      timerBest: timerBest ?? this.timerBest,
      timerNeutral: timerNeutral ?? this.timerNeutral,
      onTimer: onTimer ?? this.onTimer,
    );
  }

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      inkFaint: Color.lerp(inkFaint, other.inkFaint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      success: Color.lerp(success, other.success, t)!,
      best: Color.lerp(best, other.best, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      scoreHigh: Color.lerp(scoreHigh, other.scoreHigh, t)!,
      scoreMid: Color.lerp(scoreMid, other.scoreMid, t)!,
      scoreLow: Color.lerp(scoreLow, other.scoreLow, t)!,
      linkUp: Color.lerp(linkUp, other.linkUp, t)!,
      linkPending: Color.lerp(linkPending, other.linkPending, t)!,
      linkDown: Color.lerp(linkDown, other.linkDown, t)!,
      // Index-wise, so a channel's colour crossfades with the theme rather
      // than snapping when the two lists differ in length.
      channelSeries: <Color>[
        for (int i = 0; i < channelSeries.length; i++)
          Color.lerp(
            channelSeries[i],
            i < other.channelSeries.length
                ? other.channelSeries[i]
                : channelSeries[i],
            t,
          )!,
      ],
      channelRampCool: Color.lerp(channelRampCool, other.channelRampCool, t)!,
      channelRampHot: Color.lerp(channelRampHot, other.channelRampHot, t)!,
      timerAhead: Color.lerp(timerAhead, other.timerAhead, t)!,
      timerBehind: Color.lerp(timerBehind, other.timerBehind, t)!,
      timerBest: Color.lerp(timerBest, other.timerBest, t)!,
      timerNeutral: Color.lerp(timerNeutral, other.timerNeutral, t)!,
      onTimer: Color.lerp(onTimer, other.onTimer, t)!,
    );
  }
}
