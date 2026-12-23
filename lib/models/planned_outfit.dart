import 'package:uuid/uuid.dart';

/// A user-created outfit plan for a specific date.
class PlannedOutfit {
  final String id;
  final DateTime plannedDate;
  final String occasion;
  final String season;
  final List<String> clothingItemIds; // IDs from ClothingItem
  final String catalogOutfitId;
  final String notes;
  final bool reminderEnabled;
  final String reminderTime; // e.g. "08:00"
  final DateTime updatedAt;

  PlannedOutfit({
    String? id,
    required this.plannedDate,
    required this.occasion,
    this.season = 'All',
    this.clothingItemIds = const [],
    this.catalogOutfitId = '',
    this.notes = '',
    this.reminderEnabled = false,
    this.reminderTime = '08:00',
    DateTime? updatedAt,
  })  : id = id ?? const Uuid().v4(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'plannedDate': plannedDate.toIso8601String(),
      'occasion': occasion,
      'season': season,
      'clothingItemIds': clothingItemIds.join(','),
      'catalogOutfitId': catalogOutfitId,
      'notes': notes,
      'reminderEnabled': reminderEnabled ? 1 : 0,
      'reminderTime': reminderTime,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory PlannedOutfit.fromMap(Map<String, dynamic> map) {
    return PlannedOutfit(
      id: map['id'] as String,
      plannedDate: DateTime.parse(map['plannedDate'] as String),
      occasion: map['occasion'] as String,
      season: (map['season'] as String?) ?? 'All',
      clothingItemIds: ((map['clothingItemIds'] as String?) ?? '').isEmpty
          ? []
          : (map['clothingItemIds'] as String).split(','),
      catalogOutfitId: (map['catalogOutfitId'] as String?) ?? '',
      notes: (map['notes'] as String?) ?? '',
      reminderEnabled: map['reminderEnabled'] == true ||
          ((map['reminderEnabled'] as num?)?.toInt() ?? 0) == 1,
      reminderTime: (map['reminderTime'] as String?) ?? '08:00',
      updatedAt: DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  PlannedOutfit copyWith({
    DateTime? plannedDate,
    String? occasion,
    String? season,
    List<String>? clothingItemIds,
    String? catalogOutfitId,
    String? notes,
    bool? reminderEnabled,
    String? reminderTime,
    DateTime? updatedAt,
  }) {
    return PlannedOutfit(
      id: id,
      plannedDate: plannedDate ?? this.plannedDate,
      occasion: occasion ?? this.occasion,
      season: season ?? this.season,
      clothingItemIds: clothingItemIds ?? this.clothingItemIds,
      catalogOutfitId: catalogOutfitId ?? this.catalogOutfitId,
      notes: notes ?? this.notes,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderTime: reminderTime ?? this.reminderTime,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Returns true if this plan is for today
  bool get isToday {
    final now = DateTime.now();
    return plannedDate.year == now.year &&
        plannedDate.month == now.month &&
        plannedDate.day == now.day;
  }

  /// Returns true if this plan is for tomorrow
  bool get isTomorrow {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    return plannedDate.year == tomorrow.year &&
        plannedDate.month == tomorrow.month &&
        plannedDate.day == tomorrow.day;
  }

  /// Returns true if this plan is in the future (including today)
  bool get isUpcoming {
    final today = DateTime.now();
    final todayMidnight = DateTime(today.year, today.month, today.day);
    final planMidnight = DateTime(plannedDate.year, plannedDate.month, plannedDate.day);
    return !planMidnight.isBefore(todayMidnight);
  }
}
