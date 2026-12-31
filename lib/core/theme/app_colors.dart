import 'package:material_ui/material_ui.dart';

/// The raw palette.
///
/// Nothing outside this file names a hex value. Widgets read colours through
/// [AppPalette], which is attached to [ThemeData.extensions] and resolved with
/// `Theme.of(context).palette`.
abstract final class AppColors {
  // Brand — cerulean. One hue family (~202°) at four depths rather than four
  // colours: the identity is the *hue*, and every surface that carries it —
  // fill, wash, hairline, trace — is the same blue at a different weight.
  //
  // Split by depth because [accent] does double duty as a text and icon tint
  // on a near-white canvas as well as a button fill. A pastel cerulean can
  // only ever be one of those: [azureBright] clears 10:1 on the dark canvas
  // and would sit at 2:1 on the light one. So light takes [azure], dark takes
  // [azureBright], and the pastel end of the ramp reaches the light theme
  // through the low-alpha washes in [AppGradients] instead of through type.
  static const Color azure = Color(0xFF0E74AF);
  static const Color azureBright = Color(0xFF6FC3F2);
  static const Color azureSky = Color(0xFF3FA3DC);
  static const Color azureDeep = Color(0xFF0A5A8C);

  // Carbon — a rung below the dark canvas, cooler and nearly black. Reserved
  // for the splash, which is shown in both themes and should read as the
  // product's own surface rather than as whichever theme happens to be on.
  static const Color carbon900 = Color(0xFF04070B);
  static const Color carbon800 = Color(0xFF0C1219);

  // Neutrals — the same lightness ladder as ever, pulled off warm grey into a
  // faint blue-slate. Beige surfaces under a cerulean brand read as two
  // separate decisions; at this saturation the neutral doesn't announce a hue
  // of its own, it just stops fighting the one above.
  static const Color asphalt900 = Color(0xFF0B0F14);
  static const Color asphalt800 = Color(0xFF11161C);
  static const Color asphalt700 = Color(0xFF181E26);
  static const Color asphalt600 = Color(0xFF262E38);
  static const Color asphalt500 = Color(0xFF3A434F);

  /// The dark hairline. A step bluer and darker than [asphalt600]: between
  /// rows on [asphalt800] a lighter rule read as a stripe, and this one reads
  /// as the seam between two panels.
  static const Color asphalt650 = Color(0xFF1F2833);

  /// Dark-theme body ink — off-white with the slate cast, so a screen of type
  /// on near-black is not a screen of pure white glare.
  static const Color mist050 = Color(0xFFE8EEF4);

  /// Dark-theme secondary ink. Clears 6:1 on [asphalt900] and 5.5:1 on
  /// [asphalt800], so a caption inside a card stays readable.
  static const Color mist400 = Color(0xFF8B97A4);

  /// Type on a [azureBright] fill. White on the pastel blue sits under 2:1;
  /// this is the same hue taken nearly to black, which clears 9:1.
  static const Color azureInk = Color(0xFF06202F);

  // The faint tier is the one place the ramp splits by theme. A single grey
  // that clears 4.5:1 on near-black is already washed out on near-white and
  // vice versa; the old shared step landed under the line on the dark canvas.
  static const Color asphalt450 = Color(0xFF5F6B79);
  static const Color asphalt400 = Color(0xFF7B8794);

  // The light ramp, twice revised and for two separate reasons.
  //
  // **Less blue.** These used to carry a six-point red-to-blue spread, which
  // on a full screen of near-white does not read as a neutral with a hint of
  // the brand — it reads as a screen that has been tinted. The cast belongs to
  // the accent and to the things painted in it, not to the paper. Three points
  // is enough to keep the neutral from going warm against a cerulean button
  // and not enough to be seen as a colour.
  //
  // **Less distance between the tiers.** [paper050] on [paper100] was a nine
  // point jump onto an already very light canvas, so every card, sheet and
  // input read as a white rectangle stuck onto a grey page rather than as a
  // surface lifted off it — and [white] for the raised tier had nowhere left
  // to go above that. The ladder is now half as tall and starts lower, which
  // lets a card separate by its hairline and its shadow, the way it was drawn
  // to, instead of by sheer brightness.
  static const Color paper100 = Color(0xFFF2F5F8);
  static const Color paper050 = Color(0xFFFBFCFD);

  static const Color paper200 = Color(0xFFE3E8ED);
  static const Color paper300 = Color(0xFFD5DCE3);
  static const Color white = Color(0xFFFFFFFF);

  // Delta semantics, fixed by the product spec: green faster, red slower,
  // purple session best. Identical in both themes so muscle memory holds.
  static const Color deltaFaster = Color(0xFF23A971);
  static const Color deltaSlower = Color(0xFFD64545);
  static const Color deltaBest = Color(0xFF8B5CF6);

  static const Color warning = Color(0xFFD98324);

  /// A destructive action written as text on the dark canvas — "Delete
  /// session", "Sign out". [deltaSlower] is calibrated as a fill and sits
  /// near 3.6:1 as type on near-black; this is the same red lifted to clear
  /// 6:1. The light theme keeps [deltaSlower], which already reads as type.
  static const Color destructiveBright = Color(0xFFFF6B6B);

  /// The wash behind an inline error, in both themes. Coral rather than the
  /// delta red: an error is not a lap that went slower.
  static const Color errorWash = Color(0x1FE0553D);

  /// Error copy on [errorWash]. Pale on dark, deep on light — the wash is
  /// the same in both, so only the ink has to change.
  static const Color errorInkDark = Color(0xFFF0A493);
  static const Color errorInkLight = Color(0xFFB23B33);

  /// A device with minutes left rather than hours. Off the delta hues for the
  /// same reason [linkUp] is: a flat RaceBox is a hardware alarm, not a lap
  /// that went slower, and the two must not share a red.
  static const Color chargeCritical = Color(0xFFD65A4A);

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
  static const Color linkDown = Color(0xFF8A96A2);

  // [linkPending] as type. The mark is a mid-tone, and words in it are too
  // faint on a light screen and too dull on a dark one.
  static const Color linkPendingInkLight = Color(0xFF8A5A0C);
  static const Color linkPendingInkDark = Color(0xFFE0A84A);

  // Playback trace colours, assigned to selected channels in order so a
  // channel keeps one colour across its line, its axis labels and its
  // readout.
  //
  // Deliberately clear of the delta hues. These appear on the playback screen
  // *beside* the mini-sector strip, where green already means "faster" and red
  // "slower" — a throttle trace in that same green would be read as a lap
  // time. Amber, violet, teal, coral, slate and magenta instead: six is more
  // than a phone-width chart can carry legibly, so the list running out is a
  // signal rather than a limitation.
  //
  // No blue in the list. The same screen draws the playhead and the car marker
  // in [azure], so a blue trace would be read as chrome rather than data.
  static const List<Color> channelSeries = <Color>[
    Color(0xFFD98B2B),
    Color(0xFF8B5CD6),
    Color(0xFF1FA2A2),
    Color(0xFFD9645C),
    Color(0xFF6B7A8F),
    Color(0xFFB4569B),
  ];

  // The map line's ramp when a channel paints it. Cool for the low end of the
  // channel's own range, hot for the high — again off the delta hues, because
  // the same screen colours mini-sectors green and red for time.
  static const Color channelRampCool = Color(0xFF2B4C8C);
  static const Color channelRampMid = Color(0xFFB0588F);
  static const Color channelRampHot = Color(0xFFE8A33D);

  // The second lap of a comparison: far from the azure of the first, and from
  // the green, red and purple that already mean something about a lap.
  static const Color compareLapDeep = Color(0xFFA8328A);

  // Drawn over map tiles, so bright in both themes and edged in the dark.
  static const Color mapLap = azureBright;
  static const Color mapCompareLap = Color(0xFFF29AD8);
  static const Color mapBraking = Color(0xFFFFA32E);
  static const Color mapSteady = Color(0xFFFFFFFF);
  static const Color mapCasing = Color(0x990B0F14);
  static const Color mapLabel = Color(0xDB0B0F14);

  // The free drive map, drawn by the phone. Quiet enough for a screen to sit
  // on, in the same slate as the rest of each theme.
  static const Color mapLandDark = Color(0xFF121820);
  static const Color mapWaterDark = Color(0xFF17303F);
  static const Color mapMajorRoadDark = Color(0xFF3A4857);
  static const Color mapMinorRoadDark = Color(0xFF232D38);
  static const Color mapWaterLight = Color(0xFFC3DAE7);
  static const Color mapMinorRoadLight = Color(0xFFF3F6F8);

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
  static const Color timerNeutral = Color(0xFF262E38);

  /// The session-best purple as *type* on a stopwatch fill.
  ///
  /// [deltaBest] is calibrated against a page background and lands near 1.6:1
  /// on [timerBest] — a best lap written in it would be invisible on the very
  /// screen that flashes purple to announce it. This is the same hue lifted
  /// far enough up the ramp to clear 3:1 on all four fills, which is the bar
  /// for type this large.
  static const Color timerBestInk = Color(0xFFD4C8FF);

  // The colorblind-friendly set: blue against orange, with no red, green,
  // purple or yellow. The pairs are close in brightness, so anything painted
  // with them also needs a sign, a word or a shape.
  static const Color safeBlueBright = Color(0xFF56B4E9);
  static const Color safeBlueDeep = Color(0xFF005A8F);
  static const Color safeOrangeBright = Color(0xFFE69F00);
  static const Color safeOrangeDeep = Color(0xFF8F4E00);
  static const Color black = Color(0xFF000000);

  // The blue shared picture, and a green that reads as type on it. The light
  // picture needs a deeper green than [deltaFaster] for the same reason.
  static const Color pictureBlue = Color(0xFF0F4C75);
  static const Color pictureBlueInkMuted = Color(0xFFBFD9EA);
  static const Color pictureBlueHairline = Color(0xFF2F6A93);
  static const Color pictureBlueFaster = Color(0xFF86EBBB);
  static const Color pictureLightFaster = Color(0xFF17794F);

  // Other apps' own colours, for the buttons that open them. Theirs to
  // choose, so the same in both themes.
  static const Color messagesGreen = Color(0xFF34C759);
  static const Color whatsappGreen = Color(0xFF25D366);
  static const Color snapchatYellow = Color(0xFFFFFC00);
  static const Color facebookBlue = Color(0xFF1877F2);
  static const List<Color> instagramRamp = <Color>[
    Color(0xFFF9A03F),
    Color(0xFFE1306C),
    Color(0xFF833AB4),
  ];
}

/// Semantic colours resolved per brightness.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.colorSafe,
    required this.dataNeutral,
    required this.dataRest,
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
    required this.chargeCritical,
    required this.scoreHigh,
    required this.scoreMid,
    required this.scoreLow,
    required this.linkUp,
    required this.linkPending,
    required this.linkPendingInk,
    required this.linkDown,
    required this.channelSeries,
    required this.channelRampCool,
    required this.channelRampMid,
    required this.channelRampHot,
    required this.compareLap,
    required this.mapLap,
    required this.mapCompareLap,
    required this.mapBraking,
    required this.mapSteady,
    required this.mapCasing,
    required this.mapLabel,
    required this.mapLand,
    required this.mapWater,
    required this.mapMajorRoad,
    required this.mapMinorRoad,
    required this.timerAhead,
    required this.timerBehind,
    required this.timerBest,
    required this.timerNeutral,
    required this.timerBestInk,
    required this.onTimer,
    required this.destructive,
    required this.destructiveFill,
    required this.onDestructiveFill,
    required this.errorWash,
    required this.errorInk,
    required this.glassFill,
    required this.glassRim,
    required this.glassHighlight,
    required this.glassShadow,
    required this.sheetFill,
    required this.pressWash,
    required this.quietFill,
    required this.selectedWash,
    required this.accentWash,
    required this.sectorTones,
  });

  factory AppPalette.light({bool colorSafe = false}) =>
      colorSafe ? _light._toColorSafe() : _light;

  factory AppPalette.dark({bool colorSafe = false}) =>
      colorSafe ? _dark._toColorSafe() : _dark;

  /// The splash surface, in either theme.
  ///
  /// Deliberately not a third theme: it is the dark palette with the canvas
  /// dropped to carbon, so every ink, accent and hairline on it is already
  /// calibrated for a near-black background.
  factory AppPalette.carbon({bool colorSafe = false}) =>
      AppPalette.dark(colorSafe: colorSafe).copyWith(
        canvas: AppColors.carbon900,
        surface: AppColors.carbon800,
        surfaceRaised: AppColors.carbon800,
      );

  static const AppPalette _light = AppPalette(
    brightness: Brightness.light,
    colorSafe: false,
    dataNeutral: AppColors.azure,
    dataRest: AppColors.paper300,
    accent: AppColors.azure,
    onAccent: AppColors.white,
    canvas: AppColors.paper100,
    surface: AppColors.paper050,
    surfaceRaised: AppColors.white,
    hairline: AppColors.paper200,
    ink: AppColors.asphalt900,
    inkMuted: AppColors.asphalt450,
    inkFaint: AppColors.asphalt450,
    danger: AppColors.deltaSlower,
    success: AppColors.deltaFaster,
    best: AppColors.deltaBest,
    warning: AppColors.warning,
    chargeCritical: AppColors.chargeCritical,
    scoreHigh: AppColors.scoreHigh,
    scoreMid: AppColors.scoreMid,
    scoreLow: AppColors.scoreLow,
    linkUp: AppColors.linkUp,
    linkPending: AppColors.linkPending,
    linkPendingInk: AppColors.linkPendingInkLight,
    linkDown: AppColors.linkDown,
    channelSeries: AppColors.channelSeries,
    channelRampCool: AppColors.channelRampCool,
    channelRampMid: AppColors.channelRampMid,
    channelRampHot: AppColors.channelRampHot,
    compareLap: AppColors.compareLapDeep,
    mapLap: AppColors.mapLap,
    mapCompareLap: AppColors.mapCompareLap,
    mapBraking: AppColors.mapBraking,
    mapSteady: AppColors.mapSteady,
    mapCasing: AppColors.mapCasing,
    mapLabel: AppColors.mapLabel,
    mapLand: AppColors.paper200,
    mapWater: AppColors.mapWaterLight,
    mapMajorRoad: AppColors.white,
    mapMinorRoad: AppColors.mapMinorRoadLight,
    timerAhead: AppColors.timerAhead,
    timerBehind: AppColors.timerBehind,
    timerBest: AppColors.timerBest,
    timerNeutral: AppColors.paper200,
    timerBestInk: AppColors.timerBestInk,
    onTimer: AppColors.white,
    destructive: AppColors.deltaSlower,
    destructiveFill: AppColors.deltaSlower,
    onDestructiveFill: AppColors.white,
    errorWash: AppColors.errorWash,
    errorInk: AppColors.errorInkLight,
    glassFill: Color(0x9EFFFFFF),
    glassRim: Color(0x120B0F14),
    glassHighlight: Color(0x380B0F14),
    glassShadow: Color(0x1F0B0F14),
    sheetFill: Color(0xE0FBFCFD),
    pressWash: Color(0x0F0B0F14),
    quietFill: Color(0x140B0F14),
    selectedWash: Color(0x1A0B0F14),
    accentWash: Color(0x290E74AF),
    sectorTones: <Color>[
      Color(0xFF0E74AF),
      Color(0xFF138A8A),
      Color(0xFFB8721F),
      Color(0xFF9C3F84),
      Color(0xFF55657A),
      Color(0xFF8A6D4C),
    ],
  );

  static const AppPalette _dark = AppPalette(
    brightness: Brightness.dark,
    colorSafe: false,
    dataNeutral: AppColors.azureBright,
    dataRest: AppColors.timerNeutral,
    accent: AppColors.azureBright,
    onAccent: AppColors.azureInk,
    canvas: AppColors.asphalt900,
    surface: AppColors.asphalt800,
    surfaceRaised: AppColors.asphalt700,
    hairline: AppColors.asphalt650,
    ink: AppColors.mist050,
    inkMuted: AppColors.mist400,
    inkFaint: AppColors.asphalt400,
    danger: AppColors.deltaSlower,
    success: AppColors.deltaFaster,
    best: AppColors.deltaBest,
    warning: AppColors.warning,
    chargeCritical: AppColors.chargeCritical,
    scoreHigh: AppColors.scoreHigh,
    scoreMid: AppColors.scoreMid,
    scoreLow: AppColors.scoreLow,
    linkUp: AppColors.linkUp,
    linkPending: AppColors.linkPending,
    linkPendingInk: AppColors.linkPendingInkDark,
    linkDown: AppColors.linkDown,
    channelSeries: AppColors.channelSeries,
    channelRampCool: AppColors.channelRampCool,
    channelRampMid: AppColors.channelRampMid,
    channelRampHot: AppColors.channelRampHot,
    compareLap: AppColors.mapCompareLap,
    mapLap: AppColors.mapLap,
    mapCompareLap: AppColors.mapCompareLap,
    mapBraking: AppColors.mapBraking,
    mapSteady: AppColors.mapSteady,
    mapCasing: AppColors.mapCasing,
    mapLabel: AppColors.mapLabel,
    mapLand: AppColors.mapLandDark,
    mapWater: AppColors.mapWaterDark,
    mapMajorRoad: AppColors.mapMajorRoadDark,
    mapMinorRoad: AppColors.mapMinorRoadDark,
    timerAhead: AppColors.timerAhead,
    timerBehind: AppColors.timerBehind,
    timerBest: AppColors.timerBest,
    timerNeutral: AppColors.timerNeutral,
    timerBestInk: AppColors.timerBestInk,
    onTimer: AppColors.white,
    destructive: AppColors.destructiveBright,
    destructiveFill: AppColors.deltaSlower,
    onDestructiveFill: AppColors.white,
    errorWash: AppColors.errorWash,
    errorInk: AppColors.errorInkDark,
    glassFill: Color(0x7A222D3A),
    glassRim: Color(0x12FFFFFF),
    glassHighlight: Color(0x38FFFFFF),
    glassShadow: Color(0x66000000),
    sheetFill: Color(0xCC161D27),
    pressWash: Color(0x0FFFFFFF),
    quietFill: Color(0x14FFFFFF),
    selectedWash: Color(0x1AFFFFFF),
    accentWash: Color(0x296FC3F2),
    sectorTones: <Color>[
      Color(0xFF6FC3F2),
      Color(0xFF1FA2A2),
      Color(0xFFD98B2B),
      Color(0xFFB4569B),
      Color(0xFF6B7A8F),
      Color(0xFFA88B6A),
    ],
  );

  /// The same surfaces and type, with every colour that carries meaning moved
  /// onto blue, orange and neutrals.
  AppPalette _toColorSafe() {
    final Color blue = isDark
        ? AppColors.safeBlueBright
        : AppColors.safeBlueDeep;
    final Color orange = isDark
        ? AppColors.safeOrangeBright
        : AppColors.safeOrangeDeep;

    return copyWith(
      colorSafe: true,
      // The accent is already blue, so data that sits beside "faster" steps
      // back to grey.
      dataNeutral: inkFaint,
      success: blue,
      danger: orange,
      // Neither hue: the strongest neutral there is, paired with a star where
      // it could be taken for ordinary type.
      best: isDark ? AppColors.white : AppColors.black,
      warning: orange,
      chargeCritical: orange,
      scoreHigh: blue,
      scoreMid: inkMuted,
      scoreLow: orange,
      linkUp: blue,
      linkPending: orange,
      destructive: orange,
      // The deep orange in both themes: white is lost on the bright one.
      destructiveFill: AppColors.safeOrangeDeep,
      errorWash: orange.withValues(alpha: 0.12),
      errorInk: orange,
      timerAhead: AppColors.safeBlueDeep,
      timerBehind: AppColors.safeOrangeDeep,
      timerBest: AppColors.black,
      timerBestInk: AppColors.white,
      channelSeries: isDark
          ? const <Color>[
              Color(0xFFE69F00),
              Color(0xFF56B4E9),
              Color(0xFFE8EEF4),
              Color(0xFF2F7FC1),
              Color(0xFF8B97A4),
              Color(0xFFB8C4D0),
            ]
          : const <Color>[
              Color(0xFFA85C00),
              Color(0xFF0072B2),
              Color(0xFF0B0F14),
              Color(0xFF004466),
              Color(0xFF7B8794),
              Color(0xFF5C3A00),
            ],
      // Blue is the first lap and orange is "slower", so the second is neutral.
      compareLap: ink,
      mapCompareLap: AppColors.white,
      // One hue, so speed reads by brightness alone.
      channelRampCool: isDark
          ? const Color(0xFF2F5D9B)
          : const Color(0xFF9CCBEA),
      channelRampMid: isDark
          ? const Color(0xFF8BA9CD)
          : const Color(0xFF4E7EA2),
      channelRampHot: isDark
          ? const Color(0xFFE8F6FF)
          : const Color(0xFF00325A),
      sectorTones: isDark
          ? const <Color>[
              Color(0xFF6FC3F2),
              Color(0xFFE8EEF4),
              Color(0xFF4C8FD0),
              Color(0xFF8B97A4),
              Color(0xFFA9D8F7),
              Color(0xFFB8C4D0),
            ]
          : const <Color>[
              Color(0xFF0E74AF),
              Color(0xFF0B0F14),
              Color(0xFF3B6FB0),
              Color(0xFF5F6B79),
              Color(0xFF0A3F66),
              Color(0xFF7B8794),
            ],
    );
  }

  final Brightness brightness;

  /// True when the driver has asked for colorblind-friendly colours. Widgets
  /// read it to add the non-colour cue that goes with them.
  final bool colorSafe;

  /// Ordinary data drawn beside a delta colour. The accent, except where that
  /// would be mistaken for "faster".
  final Color dataNeutral;

  /// What was not picked: the other bars of a chart, the rest of the track.
  final Color dataRest;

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

  /// Charge that has stopped being a warning and started being a deadline.
  /// See [AppColors.chargeCritical].
  final Color chargeCritical;

  /// Session score band — `RlScoreChip`, the rating radar. Deliberately
  /// separate from [success]/[danger]/[best]: those are reserved for lap
  /// deltas by the product spec, and a score is a different kind of judgment.
  final Color scoreHigh;
  final Color scoreMid;
  final Color scoreLow;

  /// Device link state. Not the delta hues — see [AppColors.linkUp].
  final Color linkUp;
  final Color linkPending;
  final Color linkPendingInk;
  final Color linkDown;

  /// Playback trace colours, taken in order. A channel keeps its colour across
  /// the graph line, the axis labels and the readout, so the eye can follow
  /// one trace without a legend.
  final List<Color> channelSeries;

  /// The two stops the map line lerps between when a channel paints it.
  final Color channelRampCool;
  final Color channelRampMid;
  final Color channelRampHot;

  /// The second lap of a comparison. The first is [accent].
  final Color compareLap;

  /// Ink for what is drawn over map tiles, which look the same in both themes:
  /// the lap, the one it is compared with, where the car braked and where it
  /// did neither.
  final Color mapLap;
  final Color mapCompareLap;
  final Color mapBraking;
  final Color mapSteady;

  /// The dark edge that holds a line up over the ground, and the plate behind
  /// a label.
  final Color mapCasing;
  final Color mapLabel;

  /// The free drive map's ground, water and roads.
  final Color mapLand;
  final Color mapWater;
  final Color mapMajorRoad;
  final Color mapMinorRoad;

  /// Full-screen stopwatch fills. Same meaning as [success]/[danger]/[best] —
  /// ahead, behind, session best — deepened for a background rather than
  /// text, and [timerNeutral] for before there's a lap to compare against.
  final Color timerAhead;
  final Color timerBehind;
  final Color timerBest;
  final Color timerNeutral;

  /// The session-best purple as type on any of those fills — the stopwatch's
  /// best-lap readout. Lifted off [best] so it survives a purple background;
  /// see [AppColors.timerBestInk].
  final Color timerBestInk;

  /// Text and icon colour atop any of the four timer fills above. One slot
  /// because all four are dark and saturated enough for the same white to sit
  /// on top of every one of them.
  final Color onTimer;

  /// A destructive action set as type: "Delete session", "Sign out".
  final Color destructive;

  /// A destructive action as a solid button, and the mark on top of it.
  final Color destructiveFill;
  final Color onDestructiveFill;

  /// The fill behind an inline error ([RlNotice]).
  final Color errorWash;

  /// Error copy on [errorWash].
  final Color errorInk;

  /// Floating chrome — the tab bar, round header buttons, the search pill.
  /// Translucent so content scrolling beneath shows through the blur.
  final Color glassFill;

  /// The 1px edge drawn inside glass chrome.
  final Color glassRim;

  /// The brighter top edge of glass chrome, where light would catch it.
  final Color glassHighlight;

  /// The drop shadow under floating chrome.
  final Color glassShadow;

  /// Bottom sheets: glass, but denser, because a sheet holds content.
  final Color sheetFill;

  /// Laid over a row while it is held.
  final Color pressWash;

  /// A secondary button or a quiet chip: a fill, not an outline.
  final Color quietFill;

  /// Behind the selected tab and the selected segment.
  final Color selectedWash;

  /// The accent at low strength — behind an avatar's initials.
  final Color accentWash;

  /// One colour per sector when a layout's splits are drawn on its outline,
  /// cycled past the last. Deliberately no green, red or purple: those are lap
  /// deltas, and a sector painted in one would read as a verdict on it.
  final List<Color> sectorTones;

  Color sectorTone(int index) => sectorTones[index % sectorTones.length];

  bool get isDark => brightness == Brightness.dark;

  @override
  AppPalette copyWith({
    Brightness? brightness,
    bool? colorSafe,
    Color? dataNeutral,
    Color? dataRest,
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
    Color? chargeCritical,
    Color? scoreHigh,
    Color? scoreMid,
    Color? scoreLow,
    Color? linkUp,
    Color? linkPending,
    Color? linkPendingInk,
    Color? linkDown,
    List<Color>? channelSeries,
    Color? channelRampCool,
    Color? channelRampMid,
    Color? channelRampHot,
    Color? compareLap,
    Color? mapLap,
    Color? mapCompareLap,
    Color? mapBraking,
    Color? mapSteady,
    Color? mapCasing,
    Color? mapLabel,
    Color? mapLand,
    Color? mapWater,
    Color? mapMajorRoad,
    Color? mapMinorRoad,
    Color? timerAhead,
    Color? timerBehind,
    Color? timerBest,
    Color? timerNeutral,
    Color? timerBestInk,
    Color? onTimer,
    Color? destructive,
    Color? destructiveFill,
    Color? onDestructiveFill,
    Color? errorWash,
    Color? errorInk,
    Color? glassFill,
    Color? glassRim,
    Color? glassHighlight,
    Color? glassShadow,
    Color? sheetFill,
    Color? pressWash,
    Color? quietFill,
    Color? selectedWash,
    Color? accentWash,
    List<Color>? sectorTones,
  }) {
    return AppPalette(
      brightness: brightness ?? this.brightness,
      colorSafe: colorSafe ?? this.colorSafe,
      dataNeutral: dataNeutral ?? this.dataNeutral,
      dataRest: dataRest ?? this.dataRest,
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
      chargeCritical: chargeCritical ?? this.chargeCritical,
      scoreHigh: scoreHigh ?? this.scoreHigh,
      scoreMid: scoreMid ?? this.scoreMid,
      scoreLow: scoreLow ?? this.scoreLow,
      linkUp: linkUp ?? this.linkUp,
      linkPending: linkPending ?? this.linkPending,
      linkPendingInk: linkPendingInk ?? this.linkPendingInk,
      linkDown: linkDown ?? this.linkDown,
      channelSeries: channelSeries ?? this.channelSeries,
      channelRampCool: channelRampCool ?? this.channelRampCool,
      channelRampMid: channelRampMid ?? this.channelRampMid,
      channelRampHot: channelRampHot ?? this.channelRampHot,
      compareLap: compareLap ?? this.compareLap,
      mapLap: mapLap ?? this.mapLap,
      mapCompareLap: mapCompareLap ?? this.mapCompareLap,
      mapBraking: mapBraking ?? this.mapBraking,
      mapSteady: mapSteady ?? this.mapSteady,
      mapCasing: mapCasing ?? this.mapCasing,
      mapLabel: mapLabel ?? this.mapLabel,
      mapLand: mapLand ?? this.mapLand,
      mapWater: mapWater ?? this.mapWater,
      mapMajorRoad: mapMajorRoad ?? this.mapMajorRoad,
      mapMinorRoad: mapMinorRoad ?? this.mapMinorRoad,
      timerAhead: timerAhead ?? this.timerAhead,
      timerBehind: timerBehind ?? this.timerBehind,
      timerBest: timerBest ?? this.timerBest,
      timerNeutral: timerNeutral ?? this.timerNeutral,
      timerBestInk: timerBestInk ?? this.timerBestInk,
      onTimer: onTimer ?? this.onTimer,
      destructive: destructive ?? this.destructive,
      destructiveFill: destructiveFill ?? this.destructiveFill,
      onDestructiveFill: onDestructiveFill ?? this.onDestructiveFill,
      errorWash: errorWash ?? this.errorWash,
      errorInk: errorInk ?? this.errorInk,
      glassFill: glassFill ?? this.glassFill,
      glassRim: glassRim ?? this.glassRim,
      glassHighlight: glassHighlight ?? this.glassHighlight,
      glassShadow: glassShadow ?? this.glassShadow,
      sheetFill: sheetFill ?? this.sheetFill,
      pressWash: pressWash ?? this.pressWash,
      quietFill: quietFill ?? this.quietFill,
      selectedWash: selectedWash ?? this.selectedWash,
      accentWash: accentWash ?? this.accentWash,
      sectorTones: sectorTones ?? this.sectorTones,
    );
  }

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      colorSafe: t < 0.5 ? colorSafe : other.colorSafe,
      dataNeutral: Color.lerp(dataNeutral, other.dataNeutral, t)!,
      dataRest: Color.lerp(dataRest, other.dataRest, t)!,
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
      chargeCritical: Color.lerp(chargeCritical, other.chargeCritical, t)!,
      scoreHigh: Color.lerp(scoreHigh, other.scoreHigh, t)!,
      scoreMid: Color.lerp(scoreMid, other.scoreMid, t)!,
      scoreLow: Color.lerp(scoreLow, other.scoreLow, t)!,
      linkUp: Color.lerp(linkUp, other.linkUp, t)!,
      linkPending: Color.lerp(linkPending, other.linkPending, t)!,
      linkPendingInk: Color.lerp(linkPendingInk, other.linkPendingInk, t)!,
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
      channelRampMid: Color.lerp(channelRampMid, other.channelRampMid, t)!,
      channelRampHot: Color.lerp(channelRampHot, other.channelRampHot, t)!,
      compareLap: Color.lerp(compareLap, other.compareLap, t)!,
      mapLap: Color.lerp(mapLap, other.mapLap, t)!,
      mapCompareLap: Color.lerp(mapCompareLap, other.mapCompareLap, t)!,
      mapBraking: Color.lerp(mapBraking, other.mapBraking, t)!,
      mapSteady: Color.lerp(mapSteady, other.mapSteady, t)!,
      mapCasing: Color.lerp(mapCasing, other.mapCasing, t)!,
      mapLabel: Color.lerp(mapLabel, other.mapLabel, t)!,
      mapLand: Color.lerp(mapLand, other.mapLand, t)!,
      mapWater: Color.lerp(mapWater, other.mapWater, t)!,
      mapMajorRoad: Color.lerp(mapMajorRoad, other.mapMajorRoad, t)!,
      mapMinorRoad: Color.lerp(mapMinorRoad, other.mapMinorRoad, t)!,
      timerAhead: Color.lerp(timerAhead, other.timerAhead, t)!,
      timerBehind: Color.lerp(timerBehind, other.timerBehind, t)!,
      timerBest: Color.lerp(timerBest, other.timerBest, t)!,
      timerNeutral: Color.lerp(timerNeutral, other.timerNeutral, t)!,
      timerBestInk: Color.lerp(timerBestInk, other.timerBestInk, t)!,
      onTimer: Color.lerp(onTimer, other.onTimer, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      destructiveFill: Color.lerp(destructiveFill, other.destructiveFill, t)!,
      onDestructiveFill: Color.lerp(
        onDestructiveFill,
        other.onDestructiveFill,
        t,
      )!,
      errorWash: Color.lerp(errorWash, other.errorWash, t)!,
      errorInk: Color.lerp(errorInk, other.errorInk, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassRim: Color.lerp(glassRim, other.glassRim, t)!,
      glassHighlight: Color.lerp(glassHighlight, other.glassHighlight, t)!,
      glassShadow: Color.lerp(glassShadow, other.glassShadow, t)!,
      sheetFill: Color.lerp(sheetFill, other.sheetFill, t)!,
      pressWash: Color.lerp(pressWash, other.pressWash, t)!,
      quietFill: Color.lerp(quietFill, other.quietFill, t)!,
      selectedWash: Color.lerp(selectedWash, other.selectedWash, t)!,
      accentWash: Color.lerp(accentWash, other.accentWash, t)!,
      sectorTones: <Color>[
        for (int i = 0; i < sectorTones.length; i++)
          Color.lerp(sectorTones[i], other.sectorTone(i), t)!,
      ],
    );
  }
}
