import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../models/clothing_item.dart';
import '../services/local_storage_service.dart';
import '../services/wardrobe_recommendation_service.dart';
import '../services/weather_service.dart';
import '../style/app_style.dart';
import '../widgets/clothing_item_image.dart';
import 'mix_match_screen.dart';

/// Full weather screen with outfit recommendations.
class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  WeatherData? _weather;
  OutfitRecommendation? _recommendation;
  List<WardrobeLook> _looks = [];
  List<ClothingItem> _unwornItems = [];
  bool _useCurrentLocation = false;
  String _selectedCity = '';
  String _temperatureUnit = 'C';
  bool _savingLook = false;
  bool _loading = true;
  String? _error;
  final _storage = LocalStorageService();

  static const List<String> _suggestedCities = [
    'Lahore',
    'Karachi',
    'Islamabad',
    'Rawalpindi',
    'Faisalabad',
    'Sahiwal',
    'Multan',
    'Peshawar',
    'Quetta',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final useCurrentLocation = await _storage.getUseCurrentLocationWeather();
      final unit = await _storage.getTempUnit();
      final savedCity = await _storage.getCity();
      if (mounted) {
        setState(() {
          _useCurrentLocation = useCurrentLocation;
          _selectedCity = savedCity;
          _temperatureUnit = unit;
        });
      }
      final weather = useCurrentLocation
          ? await WeatherService().getCurrentLocationWeather()
          : await WeatherService().getWeather(city: savedCity);
      final recommendation = WeatherService().getOutfitRecommendation(weather);
      final items = await _storage.getAllClothingItems();
      final looks = WardrobeRecommendationService.generateLooks(
        items,
        weather: weather,
        limit: 3,
      );
      final unworn = WardrobeRecommendationService.notWornRecently(items);
      if (mounted) {
        setState(() {
          _useCurrentLocation = useCurrentLocation;
          _temperatureUnit = unit;
          _weather = weather;
          _recommendation = recommendation;
          _looks = looks;
          _unwornItems = unworn;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _setLocationMode(bool enabled) async {
    setState(() {
      _useCurrentLocation = enabled;
      _loading = true;
      _error = null;
    });
    try {
      await _storage.setUseCurrentLocationWeather(enabled);
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not save your location preference: $error';
        _loading = false;
      });
    }
  }

  String _temperature(int celsius) {
    if (_temperatureUnit.toUpperCase() == 'F') {
      return '${(celsius * 9 / 5 + 32).round()}°F';
    }
    return '$celsius°C';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: const Text('Weather & Outfit Tips'),
        elevation: 0,
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppStyle.dustyPink))
          : _error != null
              ? _weatherError()
              : _weather == null
                  ? const Center(child: Text('Weather data is unavailable.'))
                  : _buildContent(),
    );
  }

  Widget _buildContent() {
    final w = _weather!;
    final rec = _recommendation!;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              _locationToggle(),
              // ─── Weather Hero ─────────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  color: AppStyle.sageGreen,
                ),
                child: Column(
                  children: [
                    Icon(
                      _iconForCondition(w.conditionCode),
                      size: 72,
                      color: AppStyle.darkBrown,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _temperature(w.temperature),
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 56,
                        fontWeight: FontWeight.w700,
                        color: AppStyle.darkBrown,
                      ),
                    ),
                    Text(
                      w.condition,
                      style: GoogleFonts.lato(
                        fontSize: 20,
                        color: AppStyle.darkBrown.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      w.city,
                      style: AppStyle.captionStatic,
                    ),
                    const SizedBox(height: 20),
                    // Stats row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _statChip(Icons.thermostat, 'Feels Like',
                            _temperature(w.feelsLike)),
                        _statChip(Icons.water_drop_outlined, 'Humidity',
                            '${w.humidity}%'),
                        _statChip(Icons.air, 'Wind', '${w.windSpeed} km/h'),
                      ],
                    ),
                  ],
                ),
              ),
              // ─── Recommendations ──────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: AppStyle.warmCream,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rec.title, style: AppStyle.heading2Static),
                    const SizedBox(height: 16),
                    _tipSection(
                      'What to Wear',
                      Icons.check_circle_outline,
                      AppStyle.successGreen,
                      rec.whatToWear,
                    ),
                    const SizedBox(height: 16),
                    _tipSection(
                      'What to Avoid',
                      Icons.cancel_outlined,
                      AppStyle.errorRed,
                      rec.whatToAvoid,
                    ),
                    if (rec.tips.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _tipSection(
                        'Helpful Tips',
                        Icons.lightbulb_outline,
                        AppStyle.dustyPink,
                        rec.tips,
                      ),
                    ],
                    const SizedBox(height: 22),
                    _personalWardrobeSection(),
                    const SizedBox(height: 30),
                    // All weather types
                    Text('Outfit Guide by Weather',
                        style: AppStyle.heading3Static),
                    const SizedBox(height: 12),
                    _weatherGuideRow(),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _weatherError() {
    final needsCity = _error?.contains('Add your city') ?? false;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _locationToggle(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  needsCity ? Icons.location_city_outlined : Icons.cloud_off,
                  size: 52,
                  color: AppStyle.mutedGrey,
                ),
                const SizedBox(height: 14),
                Text(
                  _error ?? 'Live weather is unavailable.',
                  textAlign: TextAlign.center,
                  style: AppStyle.bodyStatic,
                ),
                const SizedBox(height: 16),
                if (needsCity)
                  ElevatedButton(
                    style: AppStyle.primaryButton,
                    onPressed: _selectCityDialog,
                    child: const Text('Select your location'),
                  )
                else
                  OutlinedButton(
                    style: AppStyle.outlineButton,
                    onPressed: _load,
                    child: const Text('Try again'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _selectCityDialog() async {
    final ctrl = TextEditingController(text: _selectedCity);
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Select Location'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                textCapitalization: TextCapitalization.words,
                decoration: AppStyle.inputDecoration(
                  label: 'City name',
                  hint: 'e.g. Lahore, Karachi, London',
                  prefixIcon: Icons.location_city_outlined,
                ),
              ),
              const SizedBox(height: 12),
              Text('Popular cities', style: AppStyle.captionStatic),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _suggestedCities
                    .map(
                      (city) => ActionChip(
                        label: Text(city),
                        onPressed: () => Navigator.of(ctx).pop(city),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: AppStyle.primaryButton,
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Show Weather'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (chosen == null || chosen.trim().isEmpty || !mounted) return;
    await _selectCity(chosen.trim());
  }

  Future<void> _selectCity(String city) async {
    setState(() {
      _selectedCity = city;
      _useCurrentLocation = false;
      _loading = true;
      _error = null;
    });
    try {
      await _storage.setUseCurrentLocationWeather(false);
      await _storage.setCity(city);
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not update location: $error';
        _loading = false;
      });
    }
  }

  Widget _locationToggle() {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Column(
        children: [
          ListTile(
            leading:
                const Icon(Icons.location_on_outlined, color: AppStyle.dustyPink),
            title: Text(
              _selectedCity.isEmpty ? 'Select your location' : _selectedCity,
              style: AppStyle.bodyStatic.copyWith(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              _useCurrentLocation
                  ? 'Using device GPS · Tap to choose a city instead'
                  : 'Tap to change city and view live temperature',
              style: AppStyle.captionStatic,
            ),
            trailing: const Icon(Icons.edit_location_alt_outlined,
                color: AppStyle.dustyPink),
            onTap: _loading ? null : _selectCityDialog,
          ),
          const Divider(color: AppStyle.lightBorder, height: 1),
          SwitchListTile(
            value: _useCurrentLocation,
            activeThumbColor: AppStyle.dustyPink,
            title: Text('Use current location',
                style: AppStyle.bodyStatic.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text(
              'Use your device location for live local weather.',
              style: AppStyle.captionStatic,
            ),
            secondary: const Icon(Icons.my_location, color: AppStyle.dustyPink),
            onChanged: _loading ? null : _setLocationMode,
          ),
        ],
      ),
    );
  }

  Widget _personalWardrobeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('From your wardrobe', style: AppStyle.heading2Static),
        const SizedBox(height: 4),
        Text(
          'Outfit pairings for ${_weather?.city ?? 'today'} using your own clothes.',
          style: AppStyle.captionStatic,
        ),
        const SizedBox(height: 12),
        if (_looks.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppStyle.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add a top and bottom (or a dress) to get complete outfit suggestions.',
                  style: AppStyle.bodyStatic,
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MixMatchScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.shuffle),
                  label: const Text('Open Mix & Match'),
                ),
              ],
            ),
          )
        else
          ..._looks.map(_personalLookCard),
        const SizedBox(height: 16),
        Text('Not worn in the last 30 days', style: AppStyle.heading3Static),
        const SizedBox(height: 4),
        Text(
          'Older pieces you may want to bring back into rotation.',
          style: AppStyle.captionStatic,
        ),
        const SizedBox(height: 10),
        if (_unwornItems.isEmpty)
          Text('No older items are due for a wear yet.',
              style: AppStyle.bodyStatic)
        else
          SizedBox(
            height: 136,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _unwornItems.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = _unwornItems[index];
                final lastWorn = item.lastWorn == null
                    ? 'Never worn'
                    : 'Last worn ${DateFormat('d MMM').format(item.lastWorn!)}';
                return Container(
                  width: 104,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppStyle.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppStyle.lightBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: ClothingItemImage(
                          item: item,
                          width: 88,
                          height: 68,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppStyle.captionStatic
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(lastWorn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppStyle.captionStatic.copyWith(fontSize: 10)),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _personalLookCard(WardrobeLook look) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(look.name,
              style: AppStyle.bodyStatic.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: look.items.length,
              separatorBuilder: (_, __) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: Icon(Icons.add, size: 16, color: AppStyle.mutedGrey),
              ),
              itemBuilder: (context, index) => ClothingItemImage(
                item: look.items[index],
                width: 54,
                height: 54,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 4,
              children: [
                TextButton(
                  onPressed: _savingLook ? null : () => _savePersonalLook(look),
                  child: const Text('Save'),
                ),
                TextButton(
                  onPressed: _savingLook ? null : () => _markLookAsWorn(look),
                  child: const Text('Wore this'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _savePersonalLook(WardrobeLook look) async {
    setState(() => _savingLook = true);
    try {
      await _storage.saveWardrobeFavorite(
        id: const Uuid().v4(),
        name: look.name,
        clothingItemIds: look.items.map((item) => item.id).toList(),
        imagePaths: look.items.map((item) => item.imagePath).toList(),
        notes: 'Suggested for ${_weather?.city ?? 'today'} weather',
      );
      if (mounted) _showMessage('Outfit saved to your favorites.');
    } catch (error) {
      if (mounted) _showMessage('Could not save this outfit: $error');
    } finally {
      if (mounted) setState(() => _savingLook = false);
    }
  }

  Future<void> _markLookAsWorn(WardrobeLook look) async {
    setState(() => _savingLook = true);
    try {
      for (final item in look.items) {
        await _storage.markWorn(
          title: item.name,
          imagePath: item.imagePath,
          source: 'wardrobe',
          sourceId: item.id,
        );
      }
      if (mounted) {
        _showMessage('Wear history updated.');
        await _load();
      }
    } catch (error) {
      if (mounted) _showMessage('Could not update wear history: $error');
    } finally {
      if (mounted) setState(() => _savingLook = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _statChip(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: AppStyle.darkBrown),
          const SizedBox(height: 4),
          Text(value,
              style: GoogleFonts.lato(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppStyle.darkBrown)),
          Text(label, style: AppStyle.captionStatic.copyWith(fontSize: 10)),
        ],
      ),
    );
  }

  Widget _tipSection(
      String title, IconData icon, Color color, List<String> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(title,
                style:
                    AppStyle.bodyStatic.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 8),
        ...items.map((tip) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 5, right: 10),
                    width: 6,
                    height: 6,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  Expanded(
                    child: Text(tip, style: AppStyle.bodyStatic),
                  ),
                ],
              ),
            )),
      ],
    );
  }

  Widget _weatherGuideRow() {
    final guides = [
      _WeatherGuide(Icons.wb_sunny, 'Hot (35°C+)',
          'Cotton kurta, lawn suit, light jeans', AppStyle.dustyPink),
      _WeatherGuide(Icons.wb_cloudy, 'Mild (16–34°C)',
          'Any medium-weight fabric, jeans, trousers', AppStyle.sageGreen),
      _WeatherGuide(Icons.ac_unit, 'Cold (≤15°C)',
          'Sweater, jacket, shawl, boots', const Color(0xFF6B99C0)),
      _WeatherGuide(
          Icons.umbrella,
          'Rainy',
          'Dark clothes, rubber soles, waterproof bag',
          const Color(0xFF7A9DB5)),
    ];
    return Column(
      children: guides.map((g) => _guideCard(g)).toList(),
    );
  }

  Widget _guideCard(_WeatherGuide g) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppStyle.lightShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: g.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(g.icon, color: g.color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g.condition,
                    style: AppStyle.bodyStatic
                        .copyWith(fontWeight: FontWeight.w700)),
                Text(g.suggestion, style: AppStyle.captionStatic, maxLines: 2),
              ],
            ),
          ),
        ],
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
      default:
        return Icons.wb_cloudy;
    }
  }
}

class _WeatherGuide {
  final IconData icon;
  final String condition;
  final String suggestion;
  final Color color;
  _WeatherGuide(this.icon, this.condition, this.suggestion, this.color);
}
