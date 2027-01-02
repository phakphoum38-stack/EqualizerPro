import 'package:flutter/material.dart';

/// Shared visual tokens for the EqualizerPro dark-neon experience.
abstract final class AppColors {
  static const bg = Color(0xFF050510);
  static const bg2 = Color(0xFF0B0B1E);
  static const card = Color(0xFF15152B);
  static const card2 = Color(0xFF1C1C38);
  static const primary = Color(0xFF7C3AED);
  static const primaryLight = Color(0xFF8B5CF6);
  static const pink = Color(0xFFEC4899);
  static const blue = Color(0xFF2563EB);
  static const cyan = Color(0xFF06B6D4);
  static const text = Color(0xFFFFFFFF);
  static const subText = Color(0xFFA1A1C0);
  static const youtube = Color(0xFFFF0000);
  static const playlistGreen = Color(0xFF22C55E);
  static const inactive = Color(0xFF8E8EA8);
  static const border = Color(0x14FFFFFF);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, pink, blue],
  );

  static const accentGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primaryLight, blue, cyan],
  );
}

abstract final class AppRadius {
  static const card = 22.0;
  static const button = 999.0;
  static const cover = 18.0;
  static const thumb = 14.0;
}
