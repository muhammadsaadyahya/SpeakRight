import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// SpeakRight design system (approved mockups: docs/design/mockups.html).
///
/// Neutral surfaces; colour only where it means something:
/// - primary indigo-violet = actions,
/// - the violet→cyan [SrColors.ai] gradient = "AI moments" (listening mic, score ring,
///   progress, Thinking…),
/// - good / warn / bad = scores and speech items, the same everywhere.
/// Light and dark are both first-class and follow the phone setting.
class SrColors extends ThemeExtension<SrColors> {
  const SrColors({
    required this.surface2,
    required this.outline,
    required this.muted,
    required this.primarySoft,
    required this.good,
    required this.goodSoft,
    required this.warn,
    required this.warnSoft,
    required this.bad,
    required this.badSoft,
  });

  final Color surface2, outline, muted, primarySoft;
  final Color good, goodSoft, warn, warnSoft, bad, badSoft;

  static const aiStops = [Color(0xFF7C4DFF), Color(0xFF5B6CF6), Color(0xFF19C3E6)];
  static const ai = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: aiStops, stops: [0, .45, 1]);

  static const light = SrColors(
    surface2: Color(0xFFF0EFF6), outline: Color(0xFFE4E3EC), muted: Color(0xFF6A6880),
    primarySoft: Color(0xFFECE9FD),
    good: Color(0xFF15803D), goodSoft: Color(0xFFE3F5EA),
    warn: Color(0xFFB45309), warnSoft: Color(0xFFFDF0DC),
    bad: Color(0xFFC2410C), badSoft: Color(0xFFFDE7DD),
  );
  static const dark = SrColors(
    surface2: Color(0xFF1E1D29), outline: Color(0xFF2A2937), muted: Color(0xFF9C9AB3),
    primarySoft: Color(0xFF241F45),
    good: Color(0xFF4ADE80), goodSoft: Color(0xFF13281C),
    warn: Color(0xFFFBBF24), warnSoft: Color(0xFF2B2210),
    bad: Color(0xFFFB7A4B), badSoft: Color(0xFF2D1A12),
  );

  /// Score bands used everywhere: >= 75 good, >= 50 needs work, else problem.
  ({Color fg, Color bg}) forScore(num? score) {
    if (score == null) return (fg: muted, bg: surface2);
    if (score >= 75) return (fg: good, bg: goodSoft);
    if (score >= 50) return (fg: warn, bg: warnSoft);
    return (fg: bad, bg: badSoft);
  }

  /// Speech-item status from the backend: good / close / work / info.
  ({Color fg, Color bg}) forStatus(String? status) => switch (status) {
        'good' => (fg: good, bg: goodSoft),
        'close' => (fg: warn, bg: warnSoft),
        'work' => (fg: bad, bg: badSoft),
        _ => (fg: muted, bg: surface2),
      };

  @override
  SrColors copyWith() => this;

  @override
  SrColors lerp(ThemeExtension<SrColors>? other, double t) {
    if (other is! SrColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return SrColors(
      surface2: l(surface2, other.surface2), outline: l(outline, other.outline),
      muted: l(muted, other.muted), primarySoft: l(primarySoft, other.primarySoft),
      good: l(good, other.good), goodSoft: l(goodSoft, other.goodSoft),
      warn: l(warn, other.warn), warnSoft: l(warnSoft, other.warnSoft),
      bad: l(bad, other.bad), badSoft: l(badSoft, other.badSoft),
    );
  }
}

extension SrTheme on BuildContext {
  SrColors get sr =>
      Theme.of(this).extension<SrColors>() ??
      (Theme.of(this).brightness == Brightness.dark ? SrColors.dark : SrColors.light);
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
}

const _display = 'PlusJakartaSans';
const _text = 'Inter';

ThemeData buildTheme(Brightness b) {
  final light = b == Brightness.light;
  final sr = light ? SrColors.light : SrColors.dark;
  final primary = light ? const Color(0xFF5B47E0) : const Color(0xFF8C7CFF);
  final bg = light ? const Color(0xFFF6F6F9) : const Color(0xFF0D0D13);
  final surface = light ? Colors.white : const Color(0xFF16161F);
  final text = light ? const Color(0xFF15141F) : const Color(0xFFF1F0F7);

  final cs = ColorScheme.fromSeed(seedColor: primary, brightness: b).copyWith(
    primary: primary,
    onPrimary: light ? Colors.white : const Color(0xFF0D0D13),
    primaryContainer: sr.primarySoft,
    onPrimaryContainer: primary,
    secondaryContainer: sr.primarySoft,
    onSecondaryContainer: primary,
    surface: bg,
    onSurface: text,
    surfaceContainerLowest: surface,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: sr.surface2,
    surfaceContainerHighest: sr.surface2,
    onSurfaceVariant: sr.muted,
    outline: sr.outline,
    outlineVariant: sr.outline,
    error: sr.bad,
  );

  final base = ThemeData(useMaterial3: true, brightness: b, colorScheme: cs, fontFamily: _text);
  TextStyle d(TextStyle? s, double size, FontWeight w, {double h = 1.2}) =>
      (s ?? const TextStyle()).copyWith(
          fontFamily: _display, fontSize: size, fontWeight: w, height: h, color: text,
          letterSpacing: -0.2);
  final t = base.textTheme;
  final textTheme = t.copyWith(
    displayLarge: d(t.displayLarge, 56, FontWeight.w800, h: 1),
    displayMedium: d(t.displayMedium, 44, FontWeight.w800, h: 1),
    displaySmall: d(t.displaySmall, 36, FontWeight.w800, h: 1.05),
    headlineMedium: d(t.headlineMedium, 26, FontWeight.w800),
    headlineSmall: d(t.headlineSmall, 22, FontWeight.w800),
    titleLarge: d(t.titleLarge, 19, FontWeight.w700),
    titleMedium: d(t.titleMedium, 16, FontWeight.w700),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: text),
    bodyLarge: t.bodyLarge?.copyWith(fontSize: 16, height: 1.5, color: text),
    bodyMedium: t.bodyMedium?.copyWith(fontSize: 14, height: 1.45, color: text),
    bodySmall: t.bodySmall?.copyWith(fontSize: 12.5, height: 1.4, color: sr.muted),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
    labelMedium: t.labelMedium?.copyWith(fontWeight: FontWeight.w600, color: sr.muted),
    labelSmall: t.labelSmall?.copyWith(
        fontWeight: FontWeight.w700, letterSpacing: 0.6, color: sr.muted, fontSize: 11),
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return base.copyWith(
    scaffoldBackgroundColor: bg,
    textTheme: textTheme,
    extensions: [sr],
    appBarTheme: AppBarTheme(
      backgroundColor: bg, surfaceTintColor: Colors.transparent, elevation: 0,
      scrolledUnderElevation: 0, centerTitle: false, foregroundColor: text,
      systemOverlayStyle: (light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(statusBarColor: Colors.transparent),
      titleTextStyle: textTheme.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: surface, elevation: 0, margin: EdgeInsets.zero, surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20), side: BorderSide(color: sr.outline)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54), shape: shape, textStyle: textTheme.labelLarge),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 54), shape: shape, foregroundColor: text,
          side: BorderSide(color: sr.outline), textStyle: textTheme.labelLarge),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: textTheme.labelLarge),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: sr.surface2, side: BorderSide.none, labelStyle: textTheme.labelMedium,
      shape: const StadiumBorder(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface, indicatorColor: sr.primarySoft, elevation: 0, height: 68,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? primary : sr.muted)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => textTheme.labelMedium!.copyWith(
          color: s.contains(WidgetState.selected) ? primary : sr.muted)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: sr.outline)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: sr.outline)),
    ),
    dividerTheme: DividerThemeData(color: sr.outline, space: 1),
    listTileTheme: ListTileThemeData(
        iconColor: sr.muted, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: sr.outline)),
        shape: WidgetStatePropertyAll(shape),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
