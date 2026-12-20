import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'litops_tokens.dart';

/// ThemeExtension providing resolved Light/Dark tokens from BuildContext.
class LitOpsPalette extends ThemeExtension<LitOpsPalette> {
  final Color canvas;
  final Color card;
  final Color strip;
  final Color subtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accentDark;
  final Color accentDarkFg;
  final Color borderSoft;
  final Color borderStrong;
  final Color iosBlue;
  final Color greenBg;
  final Color greenFg;
  final Color amberBg;
  final Color amberFg;
  final Color redBg;
  final Color redFg;
  final Color blueBg;
  final Color blueFg;
  final List<BoxShadow> cardShadow;

  const LitOpsPalette({
    required this.canvas,
    required this.card,
    required this.strip,
    required this.subtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentDark,
    required this.accentDarkFg,
    required this.borderSoft,
    required this.borderStrong,
    required this.iosBlue,
    required this.greenBg,
    required this.greenFg,
    required this.amberBg,
    required this.amberFg,
    required this.redBg,
    required this.redFg,
    required this.blueBg,
    required this.blueFg,
    required this.cardShadow,
  });

  static const light = LitOpsPalette(
    canvas: LitOpsTokens.canvasLight,
    card: LitOpsTokens.cardLight,
    strip: LitOpsTokens.stripLight,
    subtle: LitOpsTokens.subtleLight,
    textPrimary: LitOpsTokens.primaryInk,
    textSecondary: LitOpsTokens.textSecondaryLight,
    textMuted: LitOpsTokens.textMutedLight,
    accentDark: LitOpsTokens.brandBlueLight,
    accentDarkFg: Color(0xFFFFFFFF),
    borderSoft: LitOpsTokens.borderSoftLight,
    borderStrong: LitOpsTokens.borderStrongLight,
    iosBlue: LitOpsTokens.iosBlue,
    greenBg: LitOpsTokens.greenBgLight,
    greenFg: LitOpsTokens.statusGreen,
    amberBg: LitOpsTokens.amberBgLight,
    amberFg: LitOpsTokens.statusAmber,
    redBg: LitOpsTokens.redBgLight,
    redFg: LitOpsTokens.statusRed,
    blueBg: LitOpsTokens.blueBgLight,
    blueFg: LitOpsTokens.statusBlue,
    cardShadow: [
      BoxShadow(color: Color(0x08111114), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x0C111114), offset: Offset(0, 6), blurRadius: 20),
    ],
  );

  static const dark = LitOpsPalette(
    canvas: LitOpsTokens.canvasDark,
    card: LitOpsTokens.cardDark,
    strip: LitOpsTokens.stripDark,
    subtle: LitOpsTokens.subtleDark,
    textPrimary: LitOpsTokens.primaryInkDark,
    textSecondary: LitOpsTokens.textSecondaryDark,
    textMuted: LitOpsTokens.textMutedDark,
    accentDark: LitOpsTokens.brandBlueDark,
    accentDarkFg: Color(0xFFFFFFFF),
    borderSoft: LitOpsTokens.borderSoftDark,
    borderStrong: LitOpsTokens.borderStrongDark,
    iosBlue: LitOpsTokens.iosBlueDark,
    greenBg: LitOpsTokens.greenBgDark,
    greenFg: LitOpsTokens.statusGreenDark,
    amberBg: LitOpsTokens.amberBgDark,
    amberFg: LitOpsTokens.statusAmberDark,
    redBg: LitOpsTokens.redBgDark,
    redFg: LitOpsTokens.statusRedDark,
    blueBg: LitOpsTokens.blueBgDark,
    blueFg: LitOpsTokens.statusBlueDark,
    cardShadow: [
      BoxShadow(color: Color(0x59000000), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x52000000), offset: Offset(0, 8), blurRadius: 24),
    ],
  );

  @override
  LitOpsPalette copyWith({
    Color? canvas,
    Color? card,
    Color? strip,
    Color? subtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accentDark,
    Color? accentDarkFg,
    Color? borderSoft,
    Color? borderStrong,
    Color? iosBlue,
    Color? greenBg,
    Color? greenFg,
    Color? amberBg,
    Color? amberFg,
    Color? redBg,
    Color? redFg,
    Color? blueBg,
    Color? blueFg,
    List<BoxShadow>? cardShadow,
  }) {
    return LitOpsPalette(
      canvas: canvas ?? this.canvas,
      card: card ?? this.card,
      strip: strip ?? this.strip,
      subtle: subtle ?? this.subtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accentDark: accentDark ?? this.accentDark,
      accentDarkFg: accentDarkFg ?? this.accentDarkFg,
      borderSoft: borderSoft ?? this.borderSoft,
      borderStrong: borderStrong ?? this.borderStrong,
      iosBlue: iosBlue ?? this.iosBlue,
      greenBg: greenBg ?? this.greenBg,
      greenFg: greenFg ?? this.greenFg,
      amberBg: amberBg ?? this.amberBg,
      amberFg: amberFg ?? this.amberFg,
      redBg: redBg ?? this.redBg,
      redFg: redFg ?? this.redFg,
      blueBg: blueBg ?? this.blueBg,
      blueFg: blueFg ?? this.blueFg,
      cardShadow: cardShadow ?? this.cardShadow,
    );
  }

  @override
  LitOpsPalette lerp(ThemeExtension<LitOpsPalette>? other, double t) {
    if (other is! LitOpsPalette) return this;
    return LitOpsPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      strip: Color.lerp(strip, other.strip, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accentDark: Color.lerp(accentDark, other.accentDark, t)!,
      accentDarkFg: Color.lerp(accentDarkFg, other.accentDarkFg, t)!,
      borderSoft: Color.lerp(borderSoft, other.borderSoft, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      iosBlue: Color.lerp(iosBlue, other.iosBlue, t)!,
      greenBg: Color.lerp(greenBg, other.greenBg, t)!,
      greenFg: Color.lerp(greenFg, other.greenFg, t)!,
      amberBg: Color.lerp(amberBg, other.amberBg, t)!,
      amberFg: Color.lerp(amberFg, other.amberFg, t)!,
      redBg: Color.lerp(redBg, other.redBg, t)!,
      redFg: Color.lerp(redFg, other.redFg, t)!,
      blueBg: Color.lerp(blueBg, other.blueBg, t)!,
      blueFg: Color.lerp(blueFg, other.blueFg, t)!,
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
    );
  }
}

extension LitOpsThemeContext on BuildContext {
  LitOpsPalette get palette =>
      Theme.of(this).extension<LitOpsPalette>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? LitOpsPalette.dark
          : LitOpsPalette.light);
}

class AppTheme {
  static Color get accentColor =>
      LitThemeState.isDark ? LitOpsTokens.statusGreenDark : LitOpsTokens.statusGreen;

  static ThemeData _buildTheme({
    required Brightness brightness,
    required LitOpsPalette palette,
  }) {
    final baseTheme = brightness == Brightness.dark ? ThemeData.dark() : ThemeData.light();
    final textTheme = GoogleFonts.interTextTheme(baseTheme.textTheme).apply(
      bodyColor: palette.textPrimary,
      displayColor: palette.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      platform: TargetPlatform.iOS,
      brightness: brightness,
      primaryColor: palette.accentDark,
      scaffoldBackgroundColor: palette.canvas,
      cardColor: palette.card,
      dividerColor: palette.borderSoft,
      cupertinoOverrideTheme: NoDefaultCupertinoThemeData(
        brightness: brightness,
        primaryColor: palette.iosBlue,
        scaffoldBackgroundColor: palette.canvas,
        barBackgroundColor: brightness == Brightness.dark
            ? LitOpsTokens.glassBgDark
            : LitOpsTokens.glassBgLight,
        textTheme: CupertinoTextThemeData(
          primaryColor: palette.iosBlue,
          textStyle: GoogleFonts.inter(
            color: palette.textPrimary,
            fontSize: 15,
            letterSpacing: -0.25,
          ),
          navTitleTextStyle: GoogleFonts.inter(
            color: palette.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.35,
          ),
          navLargeTitleTextStyle: GoogleFonts.inter(
            color: palette.textPrimary,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.85,
          ),
        ),
      ),
      extensions: [palette],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.accentDark,
        onPrimary: palette.accentDarkFg,
        secondary: palette.iosBlue,
        onSecondary: Colors.white,
        error: palette.redFg,
        onError: Colors.white,
        surface: palette.card,
        onSurface: palette.textPrimary,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 15.0,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
          color: palette.textPrimary,
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: palette.textPrimary,
        iconTheme: IconThemeData(color: palette.textPrimary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LitOpsTokens.cardRadius),
          side: BorderSide(color: palette.borderSoft, width: 1.0),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      dividerTheme: DividerThemeData(
        color: palette.borderSoft,
        thickness: 1,
        space: 1,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accentDark,
          foregroundColor: palette.accentDarkFg,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            letterSpacing: -0.15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          backgroundColor: palette.subtle,
          elevation: 0,
          side: BorderSide(color: palette.borderSoft, width: 1.0),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.iosBlue,
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.subtle,
        hintStyle: GoogleFonts.inter(
          color: palette.textMuted,
          fontSize: 13,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: GoogleFonts.inter(
          color: palette.textSecondary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LitOpsTokens.inputRadius),
          borderSide: BorderSide(color: palette.borderSoft, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LitOpsTokens.inputRadius),
          borderSide: BorderSide(color: palette.borderSoft, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LitOpsTokens.inputRadius),
          borderSide: BorderSide(color: palette.accentDark, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LitOpsTokens.inputRadius),
          borderSide: BorderSide(color: palette.redFg, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LitOpsTokens.cardRadius),
          side: BorderSide(color: palette.borderSoft, width: 1.0),
        ),
        titleTextStyle: GoogleFonts.inter(
          color: palette.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        contentTextStyle: GoogleFonts.inter(
          color: palette.textSecondary,
          fontSize: 13,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(LitOpsTokens.sheetRadius),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.borderSoft, width: 1.0),
        ),
        textStyle: GoogleFonts.inter(
          color: palette.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return LitOpsTokens.iosGreen;
          return palette.strip;
        }),
        trackOutlineColor: WidgetStatePropertyAll(palette.borderSoft),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.subtle,
        selectedColor: palette.accentDark,
        side: BorderSide(color: palette.borderSoft),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: GoogleFonts.inter(
          color: palette.textPrimary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.accentDark,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        contentTextStyle: GoogleFonts.inter(
          color: palette.accentDarkFg,
          fontWeight: FontWeight.w600,
          fontSize: 12.0,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static final lightTheme = _buildTheme(
    brightness: Brightness.light,
    palette: LitOpsPalette.light,
  );

  static final darkTheme = _buildTheme(
    brightness: Brightness.dark,
    palette: LitOpsPalette.dark,
  );

  // Category accents (high contrast on both Light & Dark editorial surfaces)
  static const balwaanColor = Color(0xFFDC2626);
  static const buddhimaanColor = Color(0xFF111114);
  static const darpanColor = Color(0xFFB45309);
  static const kalakruthiColor = Color(0xFF15803D);

  static Color getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'balwaan':
        return LitThemeState.isDark ? LitOpsTokens.statusRedDark : balwaanColor;
      case 'buddhimaan':
        return LitThemeState.isDark ? LitOpsTokens.iosBlueDark : buddhimaanColor;
      case 'darpan':
        return LitThemeState.isDark ? LitOpsTokens.statusAmberDark : darpanColor;
      case 'kalakruthi':
        return LitThemeState.isDark ? LitOpsTokens.statusGreenDark : kalakruthiColor;
      default:
        return LitThemeState.isDark ? LitOpsTokens.iosBlueDark : LitOpsTokens.iosBlue;
    }
  }

  static Color getStatusColor(String status) {
    final p = LitThemeState.isDark ? LitOpsPalette.dark : LitOpsPalette.light;
    switch (status.toLowerCase()) {
      case 'ongoing':
      case 'completed':
      case 'results_published':
      case 'present':
      case 'approved':
      case 'published':
        return p.greenFg;
      case 'registration_open':
      case 'reg._open':
        return p.blueFg;
      case 'upcoming':
      case 'pending':
      case 'waiting':
      case 'registration_closed':
        return p.amberFg;
      case 'rejected':
      case 'cancelled':
      case 'live_ops':
        return p.redFg;
      case 'draft':
      case 'archived':
      default:
        return p.textSecondary;
    }
  }

  static Color getStatusBgColor(String status) {
    final p = LitThemeState.isDark ? LitOpsPalette.dark : LitOpsPalette.light;
    switch (status.toLowerCase()) {
      case 'ongoing':
      case 'completed':
      case 'results_published':
      case 'present':
      case 'approved':
      case 'published':
        return p.greenBg;
      case 'registration_open':
      case 'reg._open':
        return p.blueBg;
      case 'upcoming':
      case 'pending':
      case 'waiting':
      case 'registration_closed':
        return p.amberBg;
      case 'rejected':
      case 'cancelled':
      case 'live_ops':
        return p.redBg;
      case 'draft':
      case 'archived':
      default:
        return p.strip;
    }
  }
}
