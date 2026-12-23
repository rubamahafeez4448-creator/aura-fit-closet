import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class WeatherService {
  static final WeatherService _instance = WeatherService._internal();
  factory WeatherService() => _instance;
  WeatherService._internal() : _client = http.Client();
  WeatherService.forTesting(this._client);

  static const _requestTimeout = Duration(seconds: 10);
  final http.Client _client;

  /// Retrieves current weather for the city selected in the user's profile.
  Future<WeatherData> getWeather({String city = ''}) async {
    final query = city.trim();
    if (query.isEmpty) {
      throw const WeatherException(
        'Add your city in Profile to see live weather.',
      );
    }

    final geoUri = Uri.https(
      'geocoding-api.open-meteo.com',
      '/v1/search',
      {'name': query, 'count': '1', 'language': 'en', 'format': 'json'},
    );
    final geoResponse = await _request(geoUri);
    if (geoResponse.statusCode != 200) {
      throw const WeatherException('Could not find your city right now.');
    }

    final geoJson = jsonDecode(geoResponse.body) as Map<String, dynamic>;
    final results = geoJson['results'] as List<dynamic>?;
    if (results == null || results.isEmpty) {
      throw WeatherException(
          'No location found for "$query". Check the city name.');
    }
    final location = results.first as Map<String, dynamic>;
    final latitude = (location['latitude'] as num).toDouble();
    final longitude = (location['longitude'] as num).toDouble();
    final resolvedCity = location['name'] as String? ?? query;

    return _getWeatherForCoordinates(
      latitude,
      longitude,
      city: resolvedCity,
    );
  }

  /// Retrieves live weather after the user has chosen to use device location.
  Future<WeatherData> getCurrentLocationWeather() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const WeatherException(
        'Turn on location services to get weather for your current location.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const WeatherException(
        'Location permission was denied. Allow it in settings or choose a city.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const WeatherException(
        'Location permission is blocked. Allow it in app settings or choose a city.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return await _getWeatherForCoordinates(
        position.latitude,
        position.longitude,
        city: 'Current location',
      );
    } on WeatherException {
      rethrow;
    } catch (error) {
      throw WeatherException('Could not read your current location: $error');
    }
  }

  Future<WeatherData> _getWeatherForCoordinates(
    double latitude,
    double longitude, {
    required String city,
  }) async {
    final weatherUri = Uri.https(
      'api.open-meteo.com',
      '/v1/forecast',
      {
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m',
        'timezone': 'auto',
      },
    );
    final weatherResponse = await _request(weatherUri);
    if (weatherResponse.statusCode != 200) {
      throw const WeatherException('Live weather is temporarily unavailable.');
    }

    final weatherJson =
        jsonDecode(weatherResponse.body) as Map<String, dynamic>;
    final current = weatherJson['current'] as Map<String, dynamic>?;
    if (current == null) {
      throw const WeatherException('Live weather data was incomplete.');
    }
    final code = (current['weather_code'] as num).toInt();
    return WeatherData(
      city: city,
      temperature: (current['temperature_2m'] as num).round(),
      feelsLike: (current['apparent_temperature'] as num).round(),
      condition: _conditionForCode(code),
      conditionCode: _groupForCode(code),
      humidity: (current['relative_humidity_2m'] as num).round(),
      windSpeed: (current['wind_speed_10m'] as num).round(),
    );
  }

  Future<http.Response> _request(Uri uri) async {
    try {
      return await _client.get(uri).timeout(_requestTimeout);
    } catch (_) {
      throw const WeatherException(
        'Live weather could not be reached. Check your internet connection and try again.',
      );
    }
  }

  String _conditionForCode(int code) {
    if (code == 0) return 'Clear sky';
    if (code <= 3) return 'Partly cloudy';
    if (code == 45 || code == 48) return 'Fog';
    if (code <= 57) return 'Drizzle';
    if (code <= 67 || (code >= 80 && code <= 82)) return 'Rain';
    if (code <= 77 || code == 85 || code == 86) return 'Snow';
    if (code >= 95) return 'Thunderstorm';
    return 'Cloudy';
  }

  String _groupForCode(int code) {
    if (code == 0) return 'clear';
    if (code <= 3) return 'clouds';
    if (code == 45 || code == 48) return 'fog';
    if (code <= 57) return 'drizzle';
    if (code <= 67 || (code >= 80 && code <= 82)) return 'rain';
    if (code <= 77 || code == 85 || code == 86) return 'snow';
    if (code >= 95) return 'thunderstorm';
    return 'clouds';
  }

  /// Returns outfit recommendations based on weather condition and temperature.
  OutfitRecommendation getOutfitRecommendation(WeatherData weather) {
    final temp = weather.temperature;
    final condition = weather.condition.toLowerCase();

    if (condition.contains('rain') || condition.contains('storm')) {
      return OutfitRecommendation(
        type: WeatherType.rainy,
        whatToWear: [
          'Waterproof or water-resistant jacket',
          'Dark-coloured clothing (hides splashes)',
          'Cotton or quick-dry fabrics',
          'Rubber-soled footwear for grip',
        ],
        whatToAvoid: [
          'Light-coloured or white clothes',
          'Suede or leather shoes',
          'Flowing dupattas that collect water',
          'Open-toe sandals on wet streets',
        ],
        tips: [
          'Carry a compact umbrella',
          'Wear a waterproof bag or backpack',
          'Opt for shorter kameez or jeans',
        ],
      );
    } else if (temp >= 35) {
      return OutfitRecommendation(
        type: WeatherType.hot,
        whatToWear: [
          'Light cotton or lawn kurta',
          'Breathable linen or cotton trousers',
          'Light-coloured or white clothing',
          'Flat sandals or open-toe shoes',
        ],
        whatToAvoid: [
          'Synthetic or polyester fabrics',
          'Dark-coloured clothing',
          'Heavy embroidery or layers',
          'Closed shoes without ventilation',
        ],
        tips: [
          'Carry a light cotton dupatta as sun protection',
          'Stay hydrated — choose light fabrics',
          'Opt for loose fits to allow air circulation',
        ],
      );
    } else if (temp <= 15) {
      return OutfitRecommendation(
        type: WeatherType.cold,
        whatToWear: [
          'Woollen sweater or knit top',
          'Warm jacket or blazer',
          'Full-length trousers or shalwar',
          'Closed shoes or boots',
        ],
        whatToAvoid: [
          'Sleeveless or very light fabrics',
          'Shorts or very short hemlines',
          'Open sandals',
        ],
        tips: [
          'Layer up — a cardigan over a kurta works well',
          'Use a shawl or scarf for extra warmth',
          'Keep a warm jacket handy for evenings',
        ],
      );
    } else {
      // Mild 16–34°C
      return OutfitRecommendation(
        type: WeatherType.mild,
        whatToWear: [
          'Light to medium-weight fabrics',
          'Jeans or trousers in any colour',
          'Regular kurta or casual top',
          'Comfortable flat sandals or sneakers',
        ],
        whatToAvoid: [
          'Very heavy winter layers',
          'Very thin transparent fabrics',
        ],
        tips: [
          'Carry a light layer for air-conditioned spaces',
          'Great weather to experiment with colours and styles',
        ],
      );
    }
  }
}

// ─── Data classes ─────────────────────────────────────────────────────────────

class WeatherData {
  final String city;
  final int temperature; // Celsius
  final int feelsLike;
  final String condition;
  final String
      conditionCode; // 'clear', 'clouds', 'rain', 'drizzle', 'snow', 'thunderstorm'
  final int humidity;
  final int windSpeed; // km/h

  WeatherData({
    required this.city,
    required this.temperature,
    required this.feelsLike,
    required this.condition,
    required this.conditionCode,
    required this.humidity,
    required this.windSpeed,
  });
}

class WeatherException implements Exception {
  final String message;

  const WeatherException(this.message);

  @override
  String toString() => message;
}

enum WeatherType { hot, mild, cold, rainy }

class OutfitRecommendation {
  final WeatherType type;
  final List<String> whatToWear;
  final List<String> whatToAvoid;
  final List<String> tips;

  OutfitRecommendation({
    required this.type,
    required this.whatToWear,
    required this.whatToAvoid,
    required this.tips,
  });

  String get title {
    switch (type) {
      case WeatherType.hot:
        return 'Hot Weather Tips';
      case WeatherType.cold:
        return 'Cold Weather Tips';
      case WeatherType.rainy:
        return 'Rainy Day Tips';
      case WeatherType.mild:
        return 'Mild Weather Tips';
    }
  }
}
