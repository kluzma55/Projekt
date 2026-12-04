class UserProfile {
  static const double defaultDailyKcalExpenditureGoal = 2500;
  final int? id;
  final int? serverUserId;
  final String? email;
  final String name;
  final double weightKg;
  final double? targetWeightKg;
  final double heightCm;
  final int age;
  final String gender;
  final double dailyKcalGoal;
  final double dailyKcalExpenditureGoal;
  final double dailyProteinGoal;
  final double dailyCarbsGoal;
  final double dailyFatGoal;
  final double dailyWaterGoalMl; // Optional goal for water intake in ml

  UserProfile({
    this.id,
    this.serverUserId,
    this.email,
    required this.name,
    required this.weightKg,
    this.targetWeightKg,
    required this.heightCm,
    required this.age,
    required this.gender,
    required this.dailyKcalGoal,
    this.dailyKcalExpenditureGoal = defaultDailyKcalExpenditureGoal,
    required this.dailyProteinGoal,
    required this.dailyCarbsGoal,
    required this.dailyFatGoal,
    required this.dailyWaterGoalMl, // Default value for water intake
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'server_user_id': serverUserId,
      'email': email,
      'name': name,
      'weight_kg': weightKg,
      'target_weight_kg': targetWeightKg,
      'height_cm': heightCm,
      'age': age,
      'gender': gender,
      'daily_kcal_goal': dailyKcalGoal,
      'daily_kcal_expenditure_goal': dailyKcalExpenditureGoal,
      'daily_protein_goal': dailyProteinGoal,
      'daily_carbs_goal': dailyCarbsGoal,
      'daily_fat_goal': dailyFatGoal,
      'daily_water_goal_ml': dailyWaterGoalMl,
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as int?,
      serverUserId : map['server_user_id'] as int?,
      email: map['email'] as String?,
      name: map['name'] as String,
      weightKg: (map['weight_kg'] as num).toDouble(),
      targetWeightKg: (map['target_weight_kg'] as num?)?.toDouble(),
      heightCm: (map['height_cm'] as num).toDouble(),
      age: map['age'] as int,
      gender: map['gender'] as String,
      dailyKcalGoal: (map['daily_kcal_goal'] as num).toDouble(),
      dailyKcalExpenditureGoal:
          (map['daily_kcal_expenditure_goal'] as num?)?.toDouble() ??
          defaultDailyKcalExpenditureGoal,
      dailyProteinGoal: (map['daily_protein_goal'] as num).toDouble(),
      dailyCarbsGoal: (map['daily_carbs_goal'] as num).toDouble(),
      dailyFatGoal: (map['daily_fat_goal'] as num).toDouble(),
      dailyWaterGoalMl: (map['daily_water_goal_ml'] as num).toDouble(),
    );
  }
}
