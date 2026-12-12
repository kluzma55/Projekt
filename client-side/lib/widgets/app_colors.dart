import 'package:flutter/material.dart';

/// App-wide color palette — single source of truth.
abstract class AppColors {
  /// Main screen canvas and pinned header/footer/navigation bar backgrounds.
  static const background = Color(0xFFF6F7EF);

  /// Primary brand accent: main action buttons, interactive links/icons,
  /// active states, key numeric highlights, confirmation banners, and
  /// over-goal calorie ring stripes.
  static const green = Color(0xFF35634B);

  /// Slightly lighter sage-green fill for the calorie progress ring up to 100%
  /// of the daily goal (with [green] stripes overlaid when over the goal).
  static const calorieRingGreen = Color(0xFF52886B);

  /// Light green expenditure series in the Overview chart.
  static const energyExpenditureGreen = Color(0xFF9EBA83);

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

  /// Contrasting blue for hydration goal indicators.
  static const waterGoalBlue = Color(0xFF174A75);

  /// Soft blue fill for active fluid preset buttons, focused/active custom
  /// fluid input, and hydration icon badges.
  static const softBlue = Color(0xFFDCEBF7);

  /// Light blue accent for secondary/other drinks progress ring and legend.
  static const lightBlue = Color(0xFF7EC2F3);

  /// Warm amber accent for activity expenditure ring/legend, activity action
  /// buttons, and logged activity calories.
  /// Used in [DailySummaryCard], [TodayScreen], and [DiaryMainScreen].
  static const activityAmber = Color(0xFFB78B3A);

  /// Soft amber fill for circular activity icon badges in action buttons and
  /// activity diary rows. Used in [TodayScreen] and [DiaryMainScreen].
  static const activitySoftAmber = Color(0xFFF1E8D6);

  /// Crimson accent for the activity segment in [ExpenditureRingWidget] and
  /// its legend label. Used in [DailySummaryCard].
  static const activityRed = Color(0xFFA8474F);

  /// Deeper muted red for over-goal stripes when expenditure excess wraps past
  /// the basal segment onto [activityRed]. Used in [ExpenditureRingWidget].
  static const activityOverRed = Color(0xFF783137);

  /// Dusty rose accent for the protein macro progress bar.
  /// Used in [DailySummaryCard].
  static const macroProtein = Color(0xFFC4726E);

  /// Darker rose shade for over-goal stripes on the protein macro bar.
  /// Used in [DailySummaryCard].
  static const macroProteinOver = Color(0xFF8F4541);

  /// Slate blue accent for the carbohydrate macro progress bar.
  /// Used in [DailySummaryCard].
  static const macroCarbs = Color(0xFF7289A8);

  /// Darker slate-blue shade for over-goal stripes on the carbs macro bar.
  /// Used in [DailySummaryCard].
  static const macroCarbsOver = Color(0xFF475C7A);

  /// Warm ochre accent for the fat macro progress bar.
  /// Used in [DailySummaryCard].
  static const macroFat = Color(0xFFC29A5B);

  /// Darker ochre shade for over-goal stripes on the fat macro bar.
  /// Used in [DailySummaryCard].
  static const macroFatOver = Color(0xFF8E682E);

  /// Soft blue row background for diary entries counted toward fluid intake.
  /// Used in [DiaryMainScreen] and [DiaryEntryRow].
  static const fluidEntryBg = Color(0xFFDDEBF9);

  /// Blue droplet icon accent for diary entries counted toward fluid intake.
  /// Used in [DiaryMainScreen] and [DiaryEntryRow].
  static const fluidEntryIcon = Color(0xFF3F84CC);

  /// Soft sage fill for the food action button icon badge.
  /// Used in [TodayScreen] and [DiaryMainScreen].
  static const foodSoftGreen = Color(0xFFE0E8D7);

  /// Soft dusty rose fill for the "Vytvořit jídlo" action button icon badge
  /// and compact pill. Used in [TodayScreen] and [DiaryMainScreen].
  static const customFoodSoftRose = Color(0xFFF3E2E1);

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

  /// High-contrast sage-charcoal for secondary labels and legends inside
  /// [DailySummaryCard] and progress rings.
  static const summaryMuted = Color(0xFF425046);

  /// Rich sage-gray for goal denominators in macro progress bars.
  static const summaryGoalMuted = Color(0xFF4B594F);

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
