import '../data/mix_match_data.dart';
import '../models/clothing_item.dart';
import 'weather_service.dart';

class WardrobeLook {
  final List<ClothingItem> items;
  final String reason;
  final bool usesCatalogItems;

  const WardrobeLook(
    this.items, {
    this.reason = '',
    this.usesCatalogItems = false,
  });

  String get name => items.map((item) => item.name).join(' + ');
}

class WardrobeRecommendationService {
  static const _topCategoryIds = {'cat_shirts_tops', 'cat_kurtas_kameez'};
  static const _bottomCategoryIds = {'cat_shalwar_trousers', 'cat_jeans'};
  static const _onePieceCategoryIds = {'cat_dresses', 'cat_suits_formal'};
  static const _layerCategoryIds = {'cat_sweaters_jackets'};
  static const _shoesCategoryIds = {'cat_shoes_sandals'};
  static const _extraCategoryIds = {'cat_dupattas_scarves', 'cat_accessories'};

  static bool isTop(ClothingItem item) =>
      _topCategoryIds.contains(item.categoryId);

  static bool isBottom(ClothingItem item) =>
      _bottomCategoryIds.contains(item.categoryId);

  static bool isShoes(ClothingItem item) =>
      _shoesCategoryIds.contains(item.categoryId);

  static List<ClothingItem> weatherSuitableItems(
    List<ClothingItem> items,
    WeatherData weather,
  ) {
    final allowedSeasons = _seasonsFor(weather);
    final suitable = items
        .where((item) =>
            allowedSeasons.contains(item.season.toLowerCase()) ||
            item.season.toLowerCase() == 'all')
        .toList();
    return _leastWornFirst(suitable);
  }

  static List<ClothingItem> notWornRecently(
    List<ClothingItem> items, {
    DateTime? now,
    int days = 30,
  }) {
    final cutoff = (now ?? DateTime.now()).subtract(Duration(days: days));
    final result = items.where((item) {
      if (item.dateAdded.isAfter(cutoff)) return false;
      return item.lastWorn == null || item.lastWorn!.isBefore(cutoff);
    }).toList();
    result.sort((a, b) {
      if (a.lastWorn == null && b.lastWorn != null) return -1;
      if (a.lastWorn != null && b.lastWorn == null) return 1;
      final aDate = a.lastWorn ?? a.dateAdded;
      final bDate = b.lastWorn ?? b.dateAdded;
      return aDate.compareTo(bDate);
    });
    return result;
  }

  /// Generates outfit pairings strictly from the provided [items] list.
  static List<WardrobeLook> generateLooks(
    List<ClothingItem> items, {
    WeatherData? weather,
    int limit = 8,
  }) {
    final candidates = weather == null
        ? _leastWornFirst(items)
        : weatherSuitableItems(items, weather);
    final tops = candidates.where((item) => _topCategoryIds.contains(item.categoryId));
    final bottoms =
        candidates.where((item) => _bottomCategoryIds.contains(item.categoryId));
    final onePieces =
        candidates.where((item) => _onePieceCategoryIds.contains(item.categoryId));
    final layers =
        candidates.where((item) => _layerCategoryIds.contains(item.categoryId));
    final shoes =
        candidates.where((item) => _shoesCategoryIds.contains(item.categoryId));
    final extras =
        candidates.where((item) => _extraCategoryIds.contains(item.categoryId));
    final looks = <WardrobeLook>[];

    for (final top in tops) {
      final sortedBottoms = [...bottoms]
        ..sort((a, b) =>
            _colorAffinity(top.primaryColor, b.primaryColor)
                .compareTo(_colorAffinity(top.primaryColor, a.primaryColor)));
      for (final bottom in sortedBottoms) {
        final complements =
            _weatherComplements(weather, layers, shoes, extras, top.primaryColor);
        looks.add(WardrobeLook(
          [top, bottom, ...complements],
          reason: _harmonyReason(top, bottom),
        ));
        if (looks.length >= limit) return looks;
      }
    }
    for (final piece in onePieces) {
      looks.add(WardrobeLook(
        [
          piece,
          ..._weatherComplements(
              weather, layers, shoes, extras, piece.primaryColor),
        ],
        reason: 'Complete one-piece styling from your closet',
      ));
      if (looks.length >= limit) return looks;
    }
    return looks;
  }

  /// Generates auto outfit combinations from the user's wardrobe first, and
  /// pairs with built-in app catalog clothes if slots (e.g. shoes/bottoms)
  /// are missing or when the wardrobe is empty.
  static List<WardrobeLook> generateAutoCombinations(
    List<ClothingItem> wardrobeItems, {
    WeatherData? weather,
    int limit = 8,
    bool includeCatalogFallback = true,
  }) {
    final personalLooks = generateLooks(
      wardrobeItems,
      weather: weather,
      limit: limit,
    );
    if (!includeCatalogFallback || personalLooks.length >= limit) {
      return personalLooks;
    }

    final seenKeys = personalLooks
        .map((look) => look.items.map((i) => i.id).join('|'))
        .toSet();
    final combinedPool = <ClothingItem>[
      ...wardrobeItems,
      ...MixMatchData.catalogPieces,
    ];
    final filtered = weather == null
        ? combinedPool
        : weatherSuitableItems(combinedPool, weather);

    final tops = filtered.where(isTop).toList();
    final bottoms = filtered.where(isBottom).toList();
    final shoes = filtered.where(isShoes).toList();
    final layers =
        filtered.where((i) => _layerCategoryIds.contains(i.categoryId)).toList();
    final extras =
        filtered.where((i) => _extraCategoryIds.contains(i.categoryId)).toList();

    final result = [...personalLooks];
    for (final top in tops) {
      final sortedBottoms = [...bottoms]
        ..sort((a, b) =>
            _colorAffinity(top.primaryColor, b.primaryColor)
                .compareTo(_colorAffinity(top.primaryColor, a.primaryColor)));
      for (final bottom in sortedBottoms) {
        final chosenShoes = _bestMatchingPiece(shoes, top.primaryColor);
        final items = <ClothingItem>[
          top,
          bottom,
          if (chosenShoes != null) chosenShoes,
          ..._weatherComplements(weather, layers, const [], extras, top.primaryColor),
        ];
        final key = items.map((i) => i.id).join('|');
        if (seenKeys.contains(key)) continue;
        seenKeys.add(key);

        final hasCatalog = items.any((i) => i.isDemo);
        result.add(WardrobeLook(
          items,
          reason: _harmonyReason(top, bottom),
          usesCatalogItems: hasCatalog,
        ));
        if (result.length >= limit) return result;
      }
    }
    return result;
  }

  static ClothingItem? _bestMatchingPiece(
    List<ClothingItem> candidates,
    String anchorColor,
  ) {
    if (candidates.isEmpty) return null;
    final sorted = [...candidates]
      ..sort((a, b) => _colorAffinity(anchorColor, b.primaryColor)
          .compareTo(_colorAffinity(anchorColor, a.primaryColor)));
    return sorted.first;
  }

  static int _colorAffinity(String a, String b) {
    final matching = MixMatchData.matchingColors(a)
        .map((c) => c.toLowerCase())
        .toSet();
    if (matching.contains(b.toLowerCase())) return 2;
    if (a.toLowerCase() == b.toLowerCase()) return 1;
    return 0;
  }

  static String _harmonyReason(ClothingItem top, ClothingItem bottom) {
    final matching = MixMatchData.matchingColors(top.primaryColor)
        .map((c) => c.toLowerCase())
        .toSet();
    if (matching.contains(bottom.primaryColor.toLowerCase())) {
      return '${top.primaryColor} pairs cleanly with ${bottom.primaryColor}';
    }
    return '${top.category} + ${bottom.category} combination';
  }

  static List<ClothingItem> _weatherComplements(
    WeatherData? weather,
    Iterable<ClothingItem> layers,
    Iterable<ClothingItem> shoes,
    Iterable<ClothingItem> extras,
    String anchorColor,
  ) {
    final result = <ClothingItem>[];
    final isCold = weather != null && weather.temperature <= 15;
    if (isCold && layers.isNotEmpty) result.add(layers.first);
    if (shoes.isNotEmpty) {
      final bestShoe = _bestMatchingPiece(shoes.toList(), anchorColor);
      if (bestShoe != null) result.add(bestShoe);
    }
    if (extras.isNotEmpty) result.add(extras.first);
    return result;
  }

  static Set<String> _seasonsFor(WeatherData weather) {
    if (weather.conditionCode == 'rain' ||
        weather.conditionCode == 'thunderstorm') {
      return {'all', 'spring', 'autumn'};
    }
    if (weather.temperature <= 15) return {'all', 'winter', 'autumn'};
    if (weather.temperature >= 35) return {'all', 'summer'};
    return {'all', 'spring', 'autumn', 'summer'};
  }

  static List<ClothingItem> _leastWornFirst(List<ClothingItem> items) {
    final result = [...items];
    result.sort((a, b) {
      final count = a.wearCount.compareTo(b.wearCount);
      if (count != 0) return count;
      if (a.lastWorn == null && b.lastWorn != null) return -1;
      if (a.lastWorn != null && b.lastWorn == null) return 1;
      return (a.lastWorn ?? a.dateAdded)
          .compareTo(b.lastWorn ?? b.dateAdded);
    });
    return result;
  }
}
