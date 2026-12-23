import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/weather_service.dart';
import '../style/app_style.dart';

/// Compact weather card for use on the Home Screen.
class WeatherCard extends StatelessWidget {
  final WeatherData weather;
  final VoidCallback? onTap;
  final String temperatureUnit;

  const WeatherCard({
    super.key,
    required this.weather,
    this.onTap,
    this.temperatureUnit = 'C',
  });

  String _temperature(int celsius) {
    if (temperatureUnit.toUpperCase() == 'F') {
      return '${(celsius * 9 / 5 + 32).round()}°F';
    }
    return '$celsius°C';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppStyle.sageGreen,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Row(
          children: [
            // Weather icon
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppStyle.lightPink,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _iconForCondition(weather.conditionCode),
                color: AppStyle.darkBrown,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            // Weather info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _temperature(weather.temperature),
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppStyle.darkBrown,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    weather.condition,
                    style: AppStyle.bodyStatic.copyWith(
                        color: AppStyle.darkBrown.withValues(alpha: 0.8)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${weather.city}  •  Feels like ${_temperature(weather.feelsLike)}',
                    style: AppStyle.captionStatic,
                  ),
                ],
              ),
            ),
            // Arrow
            Icon(Icons.chevron_right,
                color: AppStyle.darkBrown.withValues(alpha: 0.4)),
          ],
        ),
      ),
    );
  }

  IconData _iconForCondition(String code) {
    switch (code.toLowerCase()) {
      case 'clear':
        return Icons.wb_sunny;
      case 'clouds':
        return Icons.cloud;
      case 'rain':
      case 'drizzle':
        return Icons.umbrella;
      case 'thunderstorm':
        return Icons.flash_on;
      case 'snow':
        return Icons.ac_unit;
      case 'mist':
      case 'fog':
        return Icons.cloud_queue;
      default:
        return Icons.wb_cloudy;
    }
  }
}
