import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Exact design tokens from `litops_mobile_ui_design_system_interactive_prototype.html`.
class LitOpsTokens {
  // Light Theme Palette (Default)
  static const canvasLight = Color(0xFFF6F6F8);
  static const cardLight = Color(0xFFFFFFFF);
  static const stripLight = Color(0xFFECECEF);
  static const subtleLight = Color(0xFFF2F2F5);
  // Primary Ink & Brand Accent
  static const primaryInk = Color(0xFF111114);
  static const primaryInkFgLight = Color(0xFFFFFFFF);
  static const brandBlueLight = Color(0xFF111114);
  static const brandBlueDark = Color(0xFFF5F5F7);
  static const brandIndigoLight = Color(0xFF5856D6);
  static const brandIndigoDark = Color(0xFF5E5CE6);
  static const brandTealLight = Color(0xFF0D9488);
  static const brandTealDark = Color(0xFF2DD4BF);
  static const textSecondaryLight = Color(0xFF646973);
  static const textMutedLight = Color(0xFF9398A3);
  static const borderSoftLight = Color(0x13111114); // rgba(17, 17, 20, 0.075)
  static const borderStrongLight = Color(0x24111114); // rgba(17, 17, 20, 0.14)

  // Dark Theme Palette
  static const canvasDark = Color(0xFF0B0B0D);
  static const cardDark = Color(0xFF16161A);
  static const stripDark = Color(0xFF1F1F24);
  static const subtleDark = Color(0xFF1D1D22);
  static const primaryInkDark = Color(0xFFF5F5F7);
  static const primaryInkFgDark = Color(0xFF111114);
  static const textSecondaryDark = Color(0xFFA1A1AA);
  static const textMutedDark = Color(0xFF71717A);
  static const borderSoftDark = Color(0x16FFFFFF); // rgba(255, 255, 255, 0.085)
  static const borderStrongDark = Color(0x29FFFFFF); // rgba(255, 255, 255, 0.16)

  // Accent & Glassmorphism Tokens
  static const fabCoral = Color(0xFFFF3B3B);
  static const iosDestructiveRed = Color(0xFFFF3B30);
  static const iosDestructiveRedDark = Color(0xFFFF453A);
  static const iosBlue = Color(0xFF111114);
  static const iosBlueDark = Color(0xFFF5F5F7);
  static const iosGreen = Color(0xFF34C759);
  static const iosGreenDark = Color(0xFF30D158);
  static const glassFrost = 10.0; // Optimized frosted iOS Glassmorphism blur radius
  static const glassBgLight = Color(0xC2FFFFFF); // ~76% frosted white
  static const glassBgDark = Color(0xBF222228); // ~75% frosted obsidian
  static const glassBorderLight = Color(0xB8FFFFFF);
  static const glassBorderDark = Color(0x26FFFFFF);

  // Semantic Status Chips (Light)
  static const greenBgLight = Color(0xFFECFDF3);
  static const statusGreen = Color(0xFF15803D);
  static const amberBgLight = Color(0xFFFFFBEB);
  static const statusAmber = Color(0xFFB45309);
  static const redBgLight = Color(0xFFFEF2F2);
  static const statusRed = Color(0xFFDC2626);
  static const blueBgLight = Color(0xFFECECEF);
  static const statusBlue = Color(0xFF111114);

  // Semantic Status Chips (Dark)
  static const greenBgDark = Color(0x2916A34A); // rgba(22, 163, 74, 0.16)
  static const statusGreenDark = Color(0xFF4ADE80);
  static const amberBgDark = Color(0x29D97706); // rgba(217, 119, 6, 0.16)
  static const statusAmberDark = Color(0xFFFBBF24);
  static const redBgDark = Color(0x2EDC2626); // rgba(220, 38, 38, 0.18)
  static const statusRedDark = Color(0xFFF87171);
  static const blueBgDark = Color(0x24FFFFFF); // rgba(255, 255, 255, 0.14)
  static const statusBlueDark = Color(0xFFF5F5F7);

  // Geometry & Tracking
  static const cardRadius = 22.0;
  static const stripRadius = 22.0;
  static const subtleRadius = 15.0;
  static const inputRadius = 14.0;
  static const dashedRadius = 18.0;
  static const sheetRadius = 28.0;

  // iOS Spring Motion & Transition Curves
  static const Cubic iosSpringCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Cubic iosPopCurve = Cubic(0.20, 1.08, 0.36, 1.0);
  static const Duration iosFastDuration = Duration(milliseconds: 160);
  static const Duration iosMediumDuration = Duration(milliseconds: 260);
  static const Duration iosSheetDuration = Duration(milliseconds: 340);
}

/// Global brightness tracker so static helper classes stay in lockstep with ThemeMode.
class LitThemeState {
  static bool isDark = false;
}

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const _boxName = 'app_settings';
  static const _key = 'dark_theme';

  ThemeModeNotifier() : super(_loadInitial());

  static ThemeMode _loadInitial() {
    try {
      if (Hive.isBoxOpen(_boxName)) {
        final isDark = Hive.box(_boxName).get(_key, defaultValue: false) == true;
        LitThemeState.isDark = isDark;
        return isDark ? ThemeMode.dark : ThemeMode.light;
      }
    } catch (_) {}
    LitThemeState.isDark = false;
    return ThemeMode.light;
  }

  void setDark(bool dark) {
    LitThemeState.isDark = dark;
    state = dark ? ThemeMode.dark : ThemeMode.light;
    try {
      if (Hive.isBoxOpen(_boxName)) {
        Hive.box(_boxName).put(_key, dark);
      }
    } catch (_) {}
  }

  void toggle() => setDark(state != ThemeMode.dark);
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);
