import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

ThemeData expressiveTheme(AppearanceSettings settings, {required bool dark}) {
  final accent = settings.seedColor;
  final frosted = settings.mode == AppearanceMode.translucent;
  final solid = dark ? _dark(accent) : _light(accent);
  final scheme = frosted ? _frosted(solid, settings) : solid;
  final onAccent = readableOn(accent);
  final radius = const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(20)),
  );
  ButtonStyle depth({required bool filled}) {
    return ButtonStyle(
      elevation: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.disabled) || (frosted && !filled)
            ? 0
            : states.contains(WidgetState.pressed)
            ? 1
            : (filled ? 8 : 3),
      ),
      shadowColor: WidgetStatePropertyAll(
        filled ? accent.withValues(alpha: 0.4) : const Color(0x66000000),
      ),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      ),
      shape: WidgetStatePropertyAll(radius),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.15),
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? scheme.onSurface.withValues(alpha: 0.38)
            : (filled ? onAccent : scheme.onSurface),
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? scheme.onSurface.withValues(alpha: 0.12)
            : (filled ? accent : scheme.surfaceContainerHigh),
      ),
    );
  }

  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: settings.scaffoldBackground ?? scheme.surface,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: scheme.onSurface,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: frosted
            ? BorderSide(color: scheme.outlineVariant)
            : BorderSide.none,
      ),
    ),
    // Surfaces that open over other content stay solid: text showing
    // through a menu or dialog would be unreadable.
    dialogTheme: DialogThemeData(backgroundColor: solid.surfaceContainerHigh),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: solid.surfaceContainerHigh,
    ),
    popupMenuTheme: PopupMenuThemeData(color: solid.surfaceContainer),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: solid.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
    ),
    chipTheme: ChipThemeData(
      // A shadow shows through a see-through chip as a dark smudge.
      elevation: frosted ? 0 : 3,
      pressElevation: frosted ? 0 : 1,
      shadowColor: const Color(0x55000000),
      surfaceTintColor: Colors.transparent,
      backgroundColor: frosted
          ? scheme.surfaceContainerHighest
          : scheme.surfaceContainerHigh,
      selectedColor: accent,
      checkmarkColor: onAccent,
      secondarySelectedColor: accent,
      labelStyle: TextStyle(
        color: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onAccent : scheme.onSurface,
        ),
        fontWeight: FontWeight.w700,
      ),
      secondaryLabelStyle: TextStyle(
        color: onAccent,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    filledButtonTheme: FilledButtonThemeData(style: depth(filled: true)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: depth(filled: true)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: depth(filled: false)),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.onSurface,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    // Focus uses ink, not the accent: a light accent (amber, white) is
    // unreadable as label text on a light surface.
    inputDecorationTheme: InputDecorationTheme(
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (s) => TextStyle(
          color: s.contains(WidgetState.error)
              ? scheme.error
              : scheme.onSurfaceVariant,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: scheme.onSurface, width: 2),
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(color: scheme.onInverseSurface),
      actionTextColor: scheme.inversePrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.onSurface,
      textColor: scheme.onSurface,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: accent,
      thumbColor: accent,
      overlayColor: accent.withValues(alpha: 0.16),
      inactiveTrackColor: scheme.surfaceContainerHighest,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? onAccent : scheme.outline,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? accent
            : scheme.surfaceContainerHighest,
      ),
    ),
  );
}

/// See-through versions of the panel colours, so the wallpaper carries
/// through cards, chips and buttons. Lines and secondary text are
/// lifted a little because what is behind them varies.
ColorScheme _frosted(ColorScheme base, AppearanceSettings settings) {
  final opacity = settings.translucentOpacity;
  Color glass(int argb, double strength) =>
      Color(argb).withValues(alpha: opacity * strength);
  return base.copyWith(
    onSurfaceVariant: kFrostedMuted,
    outline: const Color(0xFFB0AA9E),
    outlineVariant: const Color(0x33FFFFFF),
    primaryContainer: base.primary.withValues(alpha: 0.24),
    surfaceContainerLowest: glass(0xFF14161A, 0.5),
    surfaceContainerLow: glass(0xFF262932, 0.6),
    surfaceContainer: glass(0xFF2C2F39, 0.66),
    surfaceContainerHigh: glass(0xFF383C48, 0.72),
    // Tracks and fields, not panels: still visible at 0 opacity.
    surfaceContainerHighest: const Color(0xFF4A4F5E)
        .withValues(alpha: 0.35 + opacity * 0.45),
  );
}

ColorScheme _dark(Color accent) {
  final onAccent = readableOn(accent);
  return ColorScheme(
    brightness: Brightness.dark,
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: Color.alphaBlend(
      accent.withValues(alpha: 0.26),
      const Color(0xFF1C1D22),
    ),
    onPrimaryContainer: const Color(0xFFF4F1EA),
    secondary: const Color(0xFFD7CBB8),
    onSecondary: const Color(0xFF241E16),
    secondaryContainer: const Color(0xFF3A342C),
    onSecondaryContainer: const Color(0xFFF3EBDD),
    tertiary: const Color(0xFF8FBFB6),
    onTertiary: const Color(0xFF04221E),
    tertiaryContainer: const Color(0xFF14332E),
    onTertiaryContainer: const Color(0xFFD7F3EC),
    error: const Color(0xFFFFB4AB),
    onError: const Color(0xFF690005),
    errorContainer: const Color(0xFF93000A),
    onErrorContainer: const Color(0xFFFFDAD6),
    surface: const Color(0xFF101114),
    onSurface: const Color(0xFFF4F1EA),
    onSurfaceVariant: const Color(0xFFC8C2B6),
    outline: const Color(0xFF8E887C),
    outlineVariant: const Color(0xFF3A3834),
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
    inverseSurface: const Color(0xFFF4F1EA),
    onInverseSurface: const Color(0xFF1C1B19),
    inversePrimary: const Color(0xFF8A5A00),
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: const Color(0xFF0B0C0E),
    surfaceContainerLow: const Color(0xFF16171B),
    surfaceContainer: const Color(0xFF1C1D22),
    surfaceContainerHigh: const Color(0xFF26272D),
    surfaceContainerHighest: const Color(0xFF31323A),
  );
}

ColorScheme _light(Color accent) {
  final onAccent = readableOn(accent);
  return ColorScheme(
    brightness: Brightness.light,
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: Color.alphaBlend(
      accent.withValues(alpha: 0.26),
      const Color(0xFFFFFBF6),
    ),
    onPrimaryContainer: const Color(0xFF1C1B19),
    secondary: const Color(0xFF5C5348),
    onSecondary: const Color(0xFFFFFBF6),
    secondaryContainer: const Color(0xFFEDE4D6),
    onSecondaryContainer: const Color(0xFF241E16),
    tertiary: const Color(0xFF1F6F64),
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFD7F3EC),
    onTertiaryContainer: const Color(0xFF04221E),
    error: const Color(0xFFBA1A1A),
    onError: Colors.white,
    errorContainer: const Color(0xFFFFDAD6),
    onErrorContainer: const Color(0xFF410002),
    surface: const Color(0xFFFFFBF6),
    onSurface: const Color(0xFF1C1B19),
    onSurfaceVariant: const Color(0xFF524C44),
    outline: const Color(0xFF857C72),
    outlineVariant: const Color(0xFFE4D9CC),
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
    inverseSurface: const Color(0xFF31302E),
    onInverseSurface: const Color(0xFFF6F1E9),
    inversePrimary: const Color(0xFFFFC46B),
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: const Color(0xFFFFFFFF),
    surfaceContainerLow: const Color(0xFFF7F1E8),
    surfaceContainer: const Color(0xFFF1E9DD),
    surfaceContainerHigh: const Color(0xFFE9DFD0),
    surfaceContainerHighest: const Color(0xFFE2D6C6),
  );
}
