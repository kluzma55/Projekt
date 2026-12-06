import 'package:flutter/material.dart';
import 'app_colors.dart';

/// App-wide spacing constants derived from the Detail jídla reference layout.
abstract class AppSpacing {
  /// Horizontal outer padding for screen bodies, headers, and bottom bars.
  static const double pageHorizontal = 20.0;

  /// Vertical outer padding for screen scroll bodies.
  static const double pageVertical = 16.0;

  /// Standard padding inside bordered content cards.
  static const double cardPadding = 16.0;

  /// Vertical gap between major sections.
  static const double sectionGap = 16.0;

  /// Larger vertical gap separating a summary card from primary action rows.
  /// Used in [TodayScreen] and [DiaryMainScreen].
  static const double sectionLarge = 22.0;

  /// Vertical gap between closely related form controls.
  static const double itemGap = 12.0;

  /// Small spacing between labels and their inputs or inline elements.
  static const double smallGap = 8.0;

  /// Horizontal content padding inside text inputs and pill selectors.
  static const double inputHorizontal = 16.0;

  /// Vertical content padding inside text inputs and pill selectors.
  static const double inputVertical = 12.0;
}

/// App-wide corner radius constants.
abstract class AppRadii {
  /// Pill radius for standalone inputs, selectors, and toggle rows.
  static const double pill = 24.0;

  /// Corner radius for bordered detail/summary cards.
  static const double card = 22.0;

  /// Corner radius for tinted banners and callout cards.
  static const double banner = 20.0;

  /// Corner radius for segmented tab tracks.
  static const double segmentedTrack = 18.0;

  /// Corner radius for primary action buttons and row cards.
  static const double button = 16.0;

  /// Corner radius for compact chips, preset buttons, and inner tab pills.
  static const double chip = 14.0;

  /// Corner radius for centered modal dialogs such as the diary calendar picker.
  /// Used in [AppTheme] and [DiaryDatePickerDialog].
  static const double dialog = 28.0;
}

/// Shared typography styles matching Detail jídla across screens.
abstract class AppTextStyles {
  static const primaryButtonLabel = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.bold,
  );

  static const actionButtonLabel = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  /// Large top-level screen title (e.g., "Deník", "Zápis jídla").
  /// Used in [AppScreenHeader] and [DiaryDateHeader].
  static const screenTitle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.bold,
    color: AppColors.darkGreen,
    height: 1.05,
  );

  /// Prominent summary heading above daily progress cards (e.g., "Můj denní příjem").
  /// Used in [TodayScreen] and [DiaryMainScreen].
  static const summaryHeading = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.darkGreen,
  );

  /// Section heading (e.g., "Aktivita · podrobnosti", "Můj denní příjem").
  static const sectionTitle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: AppColors.darkGreen,
  );

  /// Primary card heading (e.g., food name or "Energie").
  static const cardTitle = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.bold,
    color: AppColors.darkGreen,
  );

  /// Form field label above an input (e.g., "Množství", "Název aktivity").
  static const fieldLabel = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.darkGreen,
  );

  /// Standard primary input/body text.
  static const body = TextStyle(
    fontSize: 16,
    color: AppColors.darkGreen,
  );

  /// Secondary muted body text.
  static const bodyMuted = TextStyle(
    fontSize: 14,
    color: AppColors.muted,
  );

  /// Small helper or caption text.
  static const caption = TextStyle(
    fontSize: 12,
    color: AppColors.muted,
  );

  /// Placeholder text inside inputs.
  static const hint = TextStyle(
    fontSize: 15,
    color: AppColors.hint,
  );

  /// Placeholder text matching 16pt numeric input fields (e.g., amount inputs).
  static const inputHint = TextStyle(
    fontSize: 16,
    color: AppColors.hint,
  );
}
