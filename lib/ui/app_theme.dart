// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';

class AppColors {
  static const ink = Color(0xFF171814);
  static const muted = Color(0xFF615E54);
  static const primary = Color(0xFFD9FA47);
  static const background = Color(0xFFF2EFE4);
  static const paper = Color(0xFFFAF7ED);
  static const line = Color(0xFFD3CDBE);
  static const booked = Color(0xFFBDB8AA);
  static const locked = Color(0xFFE1DBCE);
  static const selected = primary;
  static const danger = Color(0xFFB83B2A);

  static Color zone(SeatZone zone) => switch (zone) {
        SeatZone.standing => const Color(0xFFBC4D35),
        SeatZone.vip => const Color(0xFF7755A3),
        SeatZone.standard => const Color(0xFF28665D),
      };
}

const monoStyle = TextStyle(
  fontFamily: 'IBM Plex Mono',
  fontFamilyFallback: ['Be Vietnam Pro'],
  fontWeight: FontWeight.w500,
  fontSize: 11,
  letterSpacing: .35,
);

/// Eliminates Android 12+ stretch overscroll distortion across every scrollable
/// so typography and ticket geometry never warp when pulling past an edge.
class EncoreScrollBehavior extends MaterialScrollBehavior {
  const EncoreScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();
}

ThemeData buildTheme() {
  const corners = RoundedRectangleBorder();
  return ThemeData(
    fontFamily: 'Be Vietnam Pro',
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.ink).copyWith(
      surface: AppColors.paper,
      primary: AppColors.ink,
      onPrimary: AppColors.primary,
      onSurface: AppColors.ink,
      error: AppColors.danger,
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -1),
      titleLarge: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      bodySmall: TextStyle(fontSize: 12, color: AppColors.muted),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: TextStyle(
        fontFamily: 'Be Vietnam Pro',
        color: AppColors.paper,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
      actionTextColor: AppColors.primary,
      shape: corners,
      elevation: 4,
    ),
    chipTheme: const ChipThemeData(
      shape: corners,
      side: BorderSide(color: AppColors.line),
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.paper,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontFamily: 'Be Vietnam Pro',
        color: AppColors.ink,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: corners,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: corners,
        side: const BorderSide(color: AppColors.ink),
        foregroundColor: AppColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.paper,
      shape: corners,
    ),
  );
}
