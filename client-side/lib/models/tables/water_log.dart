class WaterLog {
  final int? id;
  final double amountMl; // Volume in ml (e.g. 250.0)
  final String date; // Date in 'YYYY-MM-DD' format

  /// True for pure water logged via Pitný režim; false for other drinks
  /// linked to a DiaryEntry.
  final bool isPureWater;

  /// Foreign key to DiaryEntry.id for "ostatní" fluid entries; null for pure water.
  final int? diaryEntryId;

  WaterLog({
    this.id,
    required this.amountMl,
    required this.date,
    this.isPureWater = true,
    this.diaryEntryId,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'amount_ml': amountMl,
      'date': date,
      'is_pure_water': isPureWater ? 1 : 0,
      'diary_entry_id': diaryEntryId,
    };
  }

  factory WaterLog.fromMap(Map<String, dynamic> map) {
    return WaterLog(
      id: map['id'] as int?,
      amountMl: (map['amount_ml'] as num).toDouble(),
      date: map['date'] as String,
      isPureWater: (map['is_pure_water'] as int? ?? 1) == 1,
      diaryEntryId: map['diary_entry_id'] as int?,
    );
  }

  WaterLog copyWith({
    int? id,
    double? amountMl,
    String? date,
    bool? isPureWater,
    int? diaryEntryId,
    bool clearDiaryEntryId = false,
  }) {
    return WaterLog(
      id: id ?? this.id,
      amountMl: amountMl ?? this.amountMl,
      date: date ?? this.date,
      isPureWater: isPureWater ?? this.isPureWater,
      diaryEntryId:
          clearDiaryEntryId ? null : (diaryEntryId ?? this.diaryEntryId),
    );
  }
}