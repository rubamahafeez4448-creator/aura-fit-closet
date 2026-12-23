import 'package:uuid/uuid.dart';

class ClothingCategory {
  final String id;
  final String name;
  final String slot;

  const ClothingCategory({
    required this.id,
    required this.name,
    required this.slot,
  });
}

/// Represents a single item in the user's personal wardrobe.
class ClothingItem {
  final String id;
  final String name;
  final String category;
  final String categoryId;
  final String subcategory;
  final String primaryColor;
  final String secondaryColor;
  final String season;       // 'All', 'Summer', 'Winter', 'Spring', 'Autumn'
  final List<String> occasions;
  final String notes;
  final String imagePath;    // Asset path, local file path, storage ref, or empty
  final String imageUrl;     // Remote Supabase Storage object path or URL
  final DateTime dateAdded;
  final DateTime updatedAt;
  final String syncStatus;   // 'pending', 'synced', 'failed'
  final bool isDemo;
  final int wearCount;
  final DateTime? lastWorn;

  ClothingItem({
    String? id,
    required this.name,
    required this.category,
    String? categoryId,
    this.subcategory = '',
    required this.primaryColor,
    this.secondaryColor = '',
    this.season = 'All',
    this.occasions = const [],
    this.notes = '',
    this.imagePath = '',
    this.imageUrl = '',
    DateTime? dateAdded,
    DateTime? updatedAt,
    this.syncStatus = 'pending',
    this.isDemo = false,
    this.wearCount = 0,
    this.lastWorn,
  })  : id = id ?? const Uuid().v4(),
        categoryId = (categoryId != null && categoryId.isNotEmpty)
            ? categoryId
            : categoryIdFor(category),
        dateAdded = dateAdded ?? DateTime.now().toUtc(),
        updatedAt = updatedAt ?? dateAdded ?? DateTime.now().toUtc();

  // Convert to Map for SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'categoryId': categoryId,
      'subcategory': subcategory,
      'primaryColor': primaryColor,
      'secondaryColor': secondaryColor,
      'season': season,
      'occasions': occasions.join(','),
      'notes': notes,
      'imagePath': imagePath,
      'imageUrl': imageUrl,
      'dateAdded': dateAdded.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'syncStatus': syncStatus,
      'isDemo': isDemo,
      'wearCount': wearCount,
      'lastWorn': lastWorn?.toIso8601String(),
    };
  }

  // Build from SQLite Map
  factory ClothingItem.fromMap(Map<String, dynamic> map) {
    final parsedDateAdded =
        DateTime.tryParse(map['dateAdded']?.toString() ?? '') ?? DateTime.now();
    final category = map['category'] as String;
    final rawCategoryId = map['categoryId'] as String?;
    return ClothingItem(
      id: map['id'] as String,
      name: map['name'] as String,
      category: category,
      categoryId: (rawCategoryId != null && rawCategoryId.isNotEmpty)
          ? rawCategoryId
          : categoryIdFor(category),
      subcategory: (map['subcategory'] as String?) ?? '',
      primaryColor: map['primaryColor'] as String,
      secondaryColor: (map['secondaryColor'] as String?) ?? '',
      season: (map['season'] as String?) ?? 'All',
      occasions: ((map['occasions'] as String?) ?? '').isEmpty
          ? []
          : (map['occasions'] as String).split(','),
      notes: (map['notes'] as String?) ?? '',
      imagePath: (map['imagePath'] as String?) ?? '',
      imageUrl: (map['imageUrl'] as String?) ?? '',
      dateAdded: parsedDateAdded,
      updatedAt:
          DateTime.tryParse(map['updatedAt']?.toString() ?? '') ?? parsedDateAdded,
      syncStatus: (map['syncStatus'] as String?) ?? 'pending',
      isDemo: map['isDemo'] == true || map['isDemo'] == 1,
      wearCount: (map['wearCount'] as num?)?.toInt() ?? 0,
      lastWorn: map['lastWorn'] == null || (map['lastWorn'] as String).isEmpty
          ? null
          : DateTime.tryParse(map['lastWorn'] as String),
    );
  }

  // Create a copy with updated fields
  ClothingItem copyWith({
    String? name,
    String? category,
    String? categoryId,
    String? subcategory,
    String? primaryColor,
    String? secondaryColor,
    String? season,
    List<String>? occasions,
    String? notes,
    String? imagePath,
    String? imageUrl,
    DateTime? updatedAt,
    String? syncStatus,
    int? wearCount,
    DateTime? lastWorn,
  }) {
    final nextCategory = category ?? this.category;
    final nextCategoryId = categoryId ??
        (category != null ? categoryIdFor(nextCategory) : this.categoryId);
    return ClothingItem(
      id: id,
      name: name ?? this.name,
      category: nextCategory,
      categoryId: nextCategoryId,
      subcategory: subcategory ?? this.subcategory,
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      season: season ?? this.season,
      occasions: occasions ?? this.occasions,
      notes: notes ?? this.notes,
      imagePath: imagePath ?? this.imagePath,
      imageUrl: imageUrl ?? this.imageUrl,
      dateAdded: dateAdded,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
      syncStatus: syncStatus ?? this.syncStatus,
      isDemo: isDemo,
      wearCount: wearCount ?? this.wearCount,
      lastWorn: lastWorn ?? this.lastWorn,
    );
  }

  // ─── Category constants & IDs ─────────────────────────────────────────────
  static const List<ClothingCategory> categoryDefinitions = [
    ClothingCategory(id: 'cat_shirts_tops', name: 'Shirts & Tops', slot: 'top'),
    ClothingCategory(id: 'cat_kurtas_kameez', name: 'Kurtas & Kameez', slot: 'top'),
    ClothingCategory(id: 'cat_shalwar_trousers', name: 'Shalwar & Trousers', slot: 'bottom'),
    ClothingCategory(id: 'cat_jeans', name: 'Jeans', slot: 'bottom'),
    ClothingCategory(id: 'cat_dresses', name: 'Dresses', slot: 'one_piece'),
    ClothingCategory(id: 'cat_suits_formal', name: 'Suits & Formal Wear', slot: 'one_piece'),
    ClothingCategory(id: 'cat_dupattas_scarves', name: 'Dupattas & Scarves', slot: 'layer'),
    ClothingCategory(id: 'cat_sweaters_jackets', name: 'Sweaters & Jackets', slot: 'layer'),
    ClothingCategory(id: 'cat_shoes_sandals', name: 'Shoes & Sandals', slot: 'shoes'),
    ClothingCategory(id: 'cat_bags', name: 'Bags', slot: 'bag'),
    ClothingCategory(id: 'cat_accessories', name: 'Accessories', slot: 'accessory'),
  ];

  static String categoryIdFor(String categoryName) {
    final normalized = categoryName.trim().toLowerCase();
    for (final def in categoryDefinitions) {
      if (def.name.toLowerCase() == normalized) return def.id;
    }
    final slug = normalized
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return slug.isEmpty ? 'cat_other' : 'cat_$slug';
  }

  static String categoryNameForId(String categoryId) {
    for (final def in categoryDefinitions) {
      if (def.id == categoryId) return def.name;
    }
    return '';
  }

  static String slotForCategory(String categoryName) {
    final normalized = categoryName.trim().toLowerCase();
    for (final def in categoryDefinitions) {
      if (def.name.toLowerCase() == normalized || def.id == normalized) {
        return def.slot;
      }
    }
    return 'other';
  }
  static const List<String> categories = [
    'Shirts & Tops',
    'Kurtas & Kameez',
    'Shalwar & Trousers',
    'Jeans',
    'Dresses',
    'Suits & Formal Wear',
    'Dupattas & Scarves',
    'Sweaters & Jackets',
    'Shoes & Sandals',
    'Bags',
    'Accessories',
  ];

  static const List<String> seasons = ['All', 'Summer', 'Winter', 'Spring', 'Autumn'];

  static const List<String> occasionOptions = [
    'Casual',
    'University',
    'Office / Formal',
    'Party',
    'Wedding / Festive',
    'Family Gathering',
    'Outdoor',  
  ];

  static const List<String> colors = [
    'White', 'Black', 'Navy Blue', 'Royal Blue', 'Sky Blue',
    'Red', 'Maroon', 'Pink', 'Dusty Pink', 'Peach',
    'Yellow', 'Mustard', 'Orange', 'Coral',
    'Green', 'Olive', 'Mint', 'Sage',
    'Purple', 'Lavender', 'Lilac',
    'Brown', 'Beige', 'Cream', 'Camel',
    'Grey', 'Charcoal', 'Silver', 'Gold', 'Multi-colour',
  ];
}
