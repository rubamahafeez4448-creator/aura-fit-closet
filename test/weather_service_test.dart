import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_aura/services/weather_service.dart';

void main() {
  test('loads current weather for the requested city', () async {
    final service = WeatherService.forTesting(
      MockClient((request) async {
        if (request.url.host == 'geocoding-api.open-meteo.com') {
          expect(request.url.queryParameters['name'], 'Sahiwal');
          return http.Response(
            jsonEncode({
              'results': [
                {'name': 'Sahiwal', 'latitude': 30.67, 'longitude': 73.1}
              ]
            }),
            200,
          );
        }
        expect(request.url.host, 'api.open-meteo.com');
        return http.Response(
          jsonEncode({
            'current': {
              'temperature_2m': 34.2,
              'apparent_temperature': 37.1,
              'weather_code': 61,
              'relative_humidity_2m': 68,
              'wind_speed_10m': 11.6,
            }
          }),
          200,
        );
      }),
    );

    final weather = await service.getWeather(city: 'Sahiwal');

    expect(weather.city, 'Sahiwal');
    expect(weather.temperature, 34);
    expect(weather.feelsLike, 37);
    expect(weather.condition, 'Rain');
    expect(weather.humidity, 68);
    expect(weather.windSpeed, 12);
  });

  test('requires a city instead of returning placeholder weather', () async {
    final service = WeatherService.forTesting(MockClient((_) async {
      fail('A request should not be made without a city.');
    }));

    await expectLater(
      service.getWeather(),
      throwsA(isA<WeatherException>()),
    );
  });
}
