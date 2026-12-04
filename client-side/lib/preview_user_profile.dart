import 'package:flutter/material.dart';

import 'models/tables/user_profile.dart';
import 'screens/user_profile_screen.dart';
import 'widgets/app_theme.dart';

void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: UserProfileScreen.preview(
        profile: UserProfile(
          name: '',
          age: 0,
          gender: '',
          weightKg: 70,
          targetWeightKg: 65,
          heightCm: 170,
          dailyKcalGoal: 1950,
          dailyProteinGoal: 120,
          dailyCarbsGoal: 225,
          dailyFatGoal: 65,
          dailyWaterGoalMl: 2000,
        ),
      ),
    ),
  );
}
