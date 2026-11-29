import 'package:flutter/material.dart';

/// App-wide color palette — single source of truth.
abstract class AppColors {
  /// Main screen canvas and pinned header/footer/navigation bar backgrounds.
  static const background = Color(0xFFF6F7EF);

  /// Primary brand accent: main action buttons, interactive links/icons,
  /// active states, key numeric highlights, and confirmation banners.
  static const green = Color(0xFF35634B);

  /// Primary dark text for headings, titles, input values, and labels.
  static const darkGreen = Color(0xFF233B2D);

  /// Soft accent fill for pills, chips, selected options, and active highlights.
  static const lightGreen = Color(0xFFE7EEDB);

  /// Subtle dividers, card outlines, and default input borders.
  static const border = Color(0xFFD5DACF);

  /// Placeholder/hint text inside input fields.
  static const hint = Color(0xFF94998F);

  /// Secondary text, captions, units, and inactive icons.
  static const muted = Color(0xFF858B80);

  /// Pure white for text/icons on dark accent surfaces and light controls.
  static const white = Colors.white;

  /// Elevated/bordered surface background for cards, inputs, and modal sheets.
  static const cardBg = Colors.white;

  /// Soft tinted surface for summary cards and subtle circular action buttons.
  static const foodCardBg = Color(0xFFEBEFE3);

  /// Primary hydration blue accent: water icons, active borders, focused fluid
  /// input outline, and add/remove fluid button icons.
  static const waterBlue = Color(0xFF4B90D6);

  /// Soft blue fill for active fluid preset buttons, focused/active custom
  /// fluid input, and hydration icon badges.
  static const softBlue = Color(0xFFDCEBF7);

  /// Light blue accent for secondary/other drinks progress ring and legend.
  static const lightBlue = Color(0xFF7EC2F3);
}
