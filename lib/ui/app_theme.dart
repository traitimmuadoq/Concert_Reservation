// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';

class AppColors {
  static const ink = Color(0xFF202339);
  static const muted = Color(0xFF747889);
  static const primary = Color(0xFF6952D9);
  static const background = Color(0xFFF7F7FA);
  static const line = Color(0xFFE6E6EE);
  static const selected = Color(0xFF272344);
  static const booked = Color(0xFFC9CAD5);
  static const locked = Color(0xFFE4E4EC);
  static Color zone(SeatZone zone) => switch (zone) {
        SeatZone.standing => const Color(0xFF239B88),
        SeatZone.vip => const Color(0xFF8A65D6),
        SeatZone.standard => const Color(0xFF508DD2),
      };
}

ThemeData buildTheme() => ThemeData(
      fontFamily: 'Roboto',
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 29,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.0,
          color: AppColors.ink,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        bodyMedium: TextStyle(fontSize: 14, color: AppColors.ink),
        bodySmall: TextStyle(fontSize: 12, color: AppColors.muted),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: const BorderSide(color: AppColors.line),
        selectedColor: const Color(0xFFEDE8FF),
        backgroundColor: Colors.white,
        labelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
            fontFamily: 'Roboto'),
      ),
    );
