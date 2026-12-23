import 'package:uuid/uuid.dart';

/// Represents a predefined sample outfit in the catalog.
class Outfit {
  static const Map<String, String> _imageAssetsByOutfitId = {
    'outfit_002': 'assets/images/jeans_02.jpg',
    'outfit_003': 'assets/images/western_01.jpg',
    'outfit_004': 'assets/images/eastern_01.jpg',
    'outfit_007': 'assets/images/formal_02.jpg',
    'outfit_009': 'assets/images/eastern_02.jpg',
    'outfit_012': 'assets/images/dress_03.jpg',
    'outfit_014': 'assets/images/wedding_01.jpg',
    'outfit_016': 'assets/images/eastern_08.jpg',
    'outfit_017': 'assets/images/eastern_07.jpg',
    'outfit_019': 'assets/images/western_06.jpg',
    'outfit_022': 'assets/images/dress_03.jpg',
    'outfit_023': 'assets/images/dress_03.jpg',
    'outfit_024': 'assets/images/formal_05.jpg',
    'outfit_025': 'assets/images/formal_05.jpg',
    'outfit_026': 'assets/images/jacket_01.jpg',
    'outfit_027': 'assets/images/scarf_02.jpg',
    'outfit_028': 'assets/images/kurta_01.jpg',
    'outfit_029': 'assets/images/eastern_01.jpg',
    'outfit_030': 'assets/images/formal_04.jpg',
    'outfit_031': 'assets/images/jeans_01.jpg',
    'outfit_032': 'assets/images/eastern_02.jpg',
    'outfit_033': 'assets/images/office_01.jpg',
    'outfit_034': 'assets/images/formal_04.jpg',
    'outfit_035': 'assets/images/dress_03.jpg',
    'outfit_036': 'assets/images/eastern_07.jpg',
    'outfit_037': 'assets/images/party_02.jpg',
    'outfit_038': 'assets/images/wedding_02.jpg',
    'outfit_039': 'assets/images/casual_01.jpg',
    'outfit_040': 'assets/images/scarf_02.jpg',
  };

  final String id;
  final String name;
  final String category;
  final String description;
  final String imageAsset;    // Asset path or color placeholder key
  final String primaryColor;
  final String occasion;
  final String season;
  final String weatherSuitability;
  final String top;           // Shirt/kurta/blouse
  final String bottom;        // Trousers/shalwar/jeans
  final String layer;         // Dupatta/scarf/jacket
  final String shoes;
  final String accessories;
  final String whyCombinationWorks;
  final String style;         // 'Eastern', 'Western', 'Fusion'
  bool isFavorite;

  Outfit({
    String? id,
    required this.name,
    required this.category,
    required this.description,
    this.imageAsset = '',
    this.primaryColor = 'Dusty Rose',
    this.occasion = 'Casual',
    this.season = 'All',
    this.weatherSuitability = 'Mild',
    this.top = '',
    this.bottom = '',
    this.layer = '',
    this.shoes = '',
    this.accessories = '',
    this.whyCombinationWorks = '',
    this.style = 'Western',
    this.isFavorite = false,
  }) : id = id ?? const Uuid().v4();

  String get resolvedImage {
    if (imageAsset.isNotEmpty) return imageAsset;
    return _imageAssetsByOutfitId[id] ?? 'assets/images/$id.jpg';
  }

  Outfit copyWith({bool? isFavorite}) {
    return Outfit(
      id: id,
      name: name,
      category: category,
      description: description,
      imageAsset: imageAsset,
      primaryColor: primaryColor,
      occasion: occasion,
      season: season,
      weatherSuitability: weatherSuitability,
      top: top,
      bottom: bottom,
      layer: layer,
      shoes: shoes,
      accessories: accessories,
      whyCombinationWorks: whyCombinationWorks,
      style: style,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  // For favorites persistence (stored as outfit id list)
  Map<String, dynamic> toFavMap() => {'id': id};

  // ─── Category constants & IDs ─────────────────────────────────────────────
  static const Map<String, String> categoryIds = {
    'All': 'outfit_cat_all',
    'Casual': 'outfit_cat_casual',
    'University': 'outfit_cat_university',
    'Office / Formal': 'outfit_cat_office_formal',
    'Party': 'outfit_cat_party',
    'Wedding / Festive': 'outfit_cat_wedding_festive',
    'Eastern Wear': 'outfit_cat_eastern',
    'Western Wear': 'outfit_cat_western',
    'Summer Wear': 'outfit_cat_summer',
    'Winter Wear': 'outfit_cat_winter',
    'Rainy Day': 'outfit_cat_rainy',
  };

  String get categoryId => categoryIds[category] ?? 'outfit_cat_other';

  static String categoryIdFor(String categoryName) =>
      categoryIds[categoryName] ?? 'outfit_cat_other';

  static const List<String> categories = [
    'All',
    'Casual',
    'University',
    'Office / Formal',
    'Party',
    'Wedding / Festive',
    'Eastern Wear',
    'Western Wear',
    'Summer Wear',
    'Winter Wear',
    'Rainy Day',
  ];
}
