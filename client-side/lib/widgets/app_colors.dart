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

  /// Warm amber accent for activity expenditure ring/legend, carbohydrate bars,
  /// activity action buttons, and logged activity calories.
  /// Used in [DailySummaryCard], [TodayScreen], and [DiaryMainScreen].
  static const activityAmber = Color(0xFFB78B3A);

  /// Soft amber fill for circular activity icon badges in action buttons and
  /// activity diary rows. Used in [TodayScreen] and [DiaryMainScreen].
  static const activitySoftAmber = Color(0xFFF1E8D6);

  /// Crimson accent for the activity segment in [ExpenditureRingWidget] and
  /// its legend label. Used in [DailySummaryCard].
  static const activityRed = Color(0xFFA8474F);

  /// Terracotta accent for the fat macro progress bar.
  /// Used in [DailySummaryCard].
  static const macroFat = Color(0xFF9C5447);

  /// Soft sage fill for the food action button icon badge.
  /// Used in [TodayScreen] and [DiaryMainScreen].
  static const foodSoftGreen = Color(0xFFE0E8D7);

  /// Tinted sage header fill for collapsible diary category cards.
  /// Used in [DiaryCollapsibleSectionCard] on [DiaryMainScreen].
  static const sectionHeaderBg = Color(0xFFDCE5CE);

  /// Subtle neutral track background for linear macro progress indicators.
  /// Used in [DailySummaryCard].
  static const progressTrack = Color(0xFFD6DDD0);

  /// Vivid destructive red shown once a swipe-to-delete gesture crosses the
  /// commit threshold, and used as foreground accent before threshold.
  /// Used in [AppSwipeToDelete].
  static const deleteRed = Color(0xFFC94242);

  /// Soft red background shown during a swipe-to-delete gesture before reaching
  /// the commit threshold. Used in [AppSwipeToDelete].
  static const deleteSoftRed = Color(0xFFF6D5D5);

  /// High-contrast dark charcoal-green for key numeric values and headings
  /// inside [DailySummaryCard] and progress rings.
  static const summaryText = Color(0xFF1F2B24);

  /// Muted sage-gray for secondary labels and legends inside [DailySummaryCard]
  /// and progress rings.
  static const summaryMuted = Color(0xFF5A665E);

  /// Soft muted text for goal denominators in macro progress bars.
  static const summaryGoalMuted = Color(0xFF6E7A72);

  /// Unfilled circular progress ring track in [IntakeRingsWidget] and
  /// [ExpenditureRingWidget].
  static const ringTrack = Color(0xFFD9DFD2);

  /// Warm cream fill for informational callout banners (e.g., [CustomActivityScreen]).
  static const infoBannerBg = Color(0xFFEFEBDE);

  /// Warm gold icon accent for informational callout banners.
  static const infoBannerAccent = Color(0xFFB19A4A);

  /// Inline validation and save error message color.
  static const errorRed = Colors.red;
}
