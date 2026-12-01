import 'package:flutter/material.dart';

import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/primitives/app_form_scaffold.dart';

/// Placeholder screen for creating a custom food item, to be implemented later.
class CustomFoodScreen extends StatelessWidget {
  final DateTime? selectedDate;

  const CustomFoodScreen({
    super.key,
    this.selectedDate,
  });

  @override
  Widget build(BuildContext context) {
    return AppFormScaffold(
      header: AppScreenHeader(
        title: 'Vlastní potravina',
        createdAt: selectedDate,
      ),
      scrollable: false,
      body: const Center(
        child: Text(
          'přidej vlastní jídlo',
          style: AppTextStyles.body,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
