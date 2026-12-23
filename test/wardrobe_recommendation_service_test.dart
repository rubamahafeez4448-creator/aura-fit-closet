import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_aura/models/clothing_item.dart';
import 'package:flutter_aura/services/wardrobe_recommendation_service.dart';
import 'package:flutter_aura/services/weather_service.dart';

void main() {
  final now = DateTime(2025, 6, 1);
  ClothingItem item(
    String name,
    String category, {
    String season = 'All',
    DateTime? lastWorn,
    DateTime? dateAdded,
    int wearCount = 0,
  }) =>
      ClothingItem(
        name: name,
        category: category,
        primaryColor: 'Navy Blue',
        season: season,
        dateAdded: dateAdded ?? DateTime(2025, 1, 1),
        lastWorn: lastWorn,
        wearCount: wearCount,
      );

  test('builds personal looks from a top and a bottom', () {
    final looks = WardrobeRecommendationService.generateLooks([
      item('Blue kurta', 'Kurtas & Kameez'),
      item('Black trousers', 'Shalwar & Trousers'),
    ]);

    expect(looks, hasLength(1));
    expect(looks.single.items.map((piece) => piece.name),
        ['Blue kurta', 'Black trousers']);
  });

  test('filters weather recommendations by season', () {
    final suitable = WardrobeRecommendationService.weatherSuitableItems(
      [
        item('Linen shirt', 'Shirts & Tops', season: 'Summer'),
        item('Wool coat', 'Sweaters & Jackets', season: 'Winter'),
      ],
      WeatherData(
        city: 'Sahiwal',
        temperature: 38,
        feelsLike: 40,
        condition: 'Clear sky',
        conditionCode: 'clear',
        humidity: 30,
        windSpeed: 10,
      ),
    );

    expect(suitable.map((piece) => piece.name), ['Linen shirt']);
  });

  test('finds older pieces not worn within the last 30 days', () {
    final pieces = [
      item('Never worn', 'Dresses', dateAdded: DateTime(2025, 1, 1)),
      item(
        'Recently worn',
        'Jeans',
        lastWorn: DateTime(2025, 5, 20),
      ),
      item(
        'Long ago',
        'Kurtas & Kameez',
        lastWorn: DateTime(2025, 4, 1),
      ),
      item('New arrival', 'Shirts & Tops', dateAdded: DateTime(2025, 5, 20)),
    ];

    final result = WardrobeRecommendationService.notWornRecently(
      pieces,
      now: now,
    );

    expect(result.map((piece) => piece.name), ['Never worn', 'Long ago']);
  });
}
