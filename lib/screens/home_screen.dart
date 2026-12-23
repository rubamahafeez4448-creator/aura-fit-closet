import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../style/app_style.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/weather_card.dart';
import '../services/auth_service.dart';
import '../services/weather_service.dart';
import '../services/local_storage_service.dart';
import '../models/planned_outfit.dart';
import '../models/clothing_item.dart';
import '../widgets/clothing_item_image.dart';
import 'wardrobe_screen.dart';
import 'outfit_planner_screen.dart';
import 'favorites_screen.dart';
import 'profile_screen.dart';
import 'weather_screen.dart';
import 'add_clothes_screen.dart';
import 'mix_match_screen.dart';
import 'search_screen.dart';

/// Main home screen — acts as the shell with bottom navigation.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final _homeContentKey = GlobalKey<_HomeContentState>();

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      _HomeContent(
        key: _homeContentKey,
        onWeatherTap: () => _navigateTo(const WeatherScreen()),
        onAddClothes: () => _navigateTo(const AddClothesScreen()),
        onWardrobe: () => setState(() => _currentIndex = 1),
        onPlanner: () => setState(() => _currentIndex = 2),
        onMixMatch: () => _navigateTo(const MixMatchScreen()),
        onSearch: () => _navigateTo(const SearchScreen()),
      ),
      const WardrobeScreen(),
      const OutfitPlannerScreen(),
      const FavoritesScreen(),
      const ProfileScreen(),
    ];
  }

  Future<void> _navigateTo(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted && _currentIndex == 0) {
      _homeContentKey.currentState?._load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
      ),
    );
  }
}

// ─── Home Content ─────────────────────────────────────────────────────────────

class _HomeContent extends StatefulWidget {
  final VoidCallback onWeatherTap;
  final VoidCallback onAddClothes;
  final VoidCallback onWardrobe;
  final VoidCallback onPlanner;
  final VoidCallback onMixMatch;
  final VoidCallback onSearch;

  const _HomeContent({
    super.key,
    required this.onWeatherTap,
    required this.onAddClothes,
    required this.onWardrobe,
    required this.onPlanner,
    required this.onMixMatch,
    required this.onSearch,
  });

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  String _userName = '';
  WeatherData? _weather;
  String? _weatherError;
  PlannedOutfit? _todayPlan;
  PlannedOutfit? _tomorrowPlan;
  List<ClothingItem> _recentItems = [];
  String _temperatureUnit = 'C';
  final _storage = LocalStorageService();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceSync = false}) async {
    try {
      await _storage.syncWithCloud(force: forceSync);
    } catch (_) {}
    final profile = await _storage.getProfile();
    final user = await AuthService().currentUser();
    final city = await _storage.getCity();
    final temperatureUnit = await _storage.getTempUnit();
    WeatherData? weather;
    String? weatherError;
    try {
      weather = await _storage.getUseCurrentLocationWeather()
          ? await WeatherService().getCurrentLocationWeather()
          : await WeatherService().getWeather(city: city);
    } catch (error) {
      weatherError = error.toString();
    }
    final plans = await _storage.getAllPlannedOutfits();
    final items = await _storage.getAllClothingItems();

    PlannedOutfit? todayPlan;
    PlannedOutfit? tomorrowPlan;
    for (final p in plans) {
      if (p.isToday) todayPlan = p;
      if (p.isTomorrow) tomorrowPlan = p;
    }

    if (mounted) {
      setState(() {
        _userName = (profile?.fullName.isNotEmpty == true)
            ? profile!.fullName
            : (user?.fullName ?? '');
        _weather = weather;
        _weatherError = weatherError;
        _temperatureUnit = temperatureUnit;
        _todayPlan = todayPlan;
        _tomorrowPlan = tomorrowPlan;
        _recentItems = items.take(4).toList();
      });
    }
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      body: RefreshIndicator(
        onRefresh: () => _load(forceSync: true),
        color: AppStyle.dustyPink,
        child: CustomScrollView(
          slivers: [
            // ─── App Bar ──────────────────────────────────────────────────
            SliverAppBar(
              pinned: false,
              floating: true,
              backgroundColor: AppStyle.warmCream,
              elevation: 0,
              expandedHeight: 100,
              flexibleSpace: FlexibleSpaceBar(
                background: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$_greeting${_userName.isNotEmpty ? "," : "!"}',
                                style: AppStyle.captionStatic,
                              ),
                              if (_userName.isNotEmpty)
                                Text(
                                  _userName.split(' ').first,
                                  style: AppStyle.heading2Static,
                                ),
                            ],
                          ),
                        ),
                        // Search button
                        GestureDetector(
                          onTap: widget.onSearch,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppStyle.white,
                              shape: BoxShape.circle,
                              boxShadow: AppStyle.lightShadow,
                            ),
                            child: const Icon(Icons.search,
                                color: AppStyle.darkBrown, size: 22),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Logo
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: AppStyle.dustyPink,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.auto_awesome,
                              color: Colors.white, size: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildListDelegate([
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      // ─── Weather card ─────────────────────────────────
                      if (_weather != null)
                        WeatherCard(
                          weather: _weather!,
                          temperatureUnit: _temperatureUnit,
                          onTap: widget.onWeatherTap,
                        )
                      else
                        _weatherStatusCard(),
                      const SizedBox(height: 20),
                      // ─── Today's outfit ───────────────────────────────
                      _sectionTitle("Today's Outfit"),
                      const SizedBox(height: 10),
                      _todayPlan != null
                          ? _planCard(_todayPlan!, isToday: true)
                          : _emptyPlanCard(
                              'No outfit planned for today',
                              'Plan an Outfit',
                              widget.onPlanner,
                            ),
                      const SizedBox(height: 20),
                      // ─── Plan Tomorrow ────────────────────────────────
                      _planTomorrowBanner(),
                      const SizedBox(height: 20),
                      // ─── Quick Actions ────────────────────────────────
                      _sectionTitle('Quick Actions'),
                      const SizedBox(height: 10),
                      _quickActionsGrid(),
                      const SizedBox(height: 20),
                      // ─── Recent wardrobe ──────────────────────────────
                      if (_recentItems.isNotEmpty) ...[
                        _sectionTitle('Recently Added'),
                        const SizedBox(height: 10),
                        _recentClothingRow(),
                        const SizedBox(height: 20),
                      ],
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weatherStatusCard() {
    return GestureDetector(
      onTap: widget.onWeatherTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppStyle.sageGreen,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_outlined, color: AppStyle.dustyPink),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _weatherError ?? 'Loading live weather...',
                style: AppStyle.bodyStatic,
              ),
            ),
            IconButton(
              tooltip: 'Weather details',
              onPressed: widget.onWeatherTap,
              icon: const Icon(Icons.chevron_right, color: AppStyle.dustyPink),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(title, style: AppStyle.heading3Static);
  }

  Widget _planCard(PlannedOutfit plan, {required bool isToday}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppStyle.dustyPink.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppStyle.dustyPink.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppStyle.dustyPink,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.checkroom, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan.occasion,
                    style: AppStyle.bodyStatic
                        .copyWith(fontWeight: FontWeight.w700)),
                Text(
                  '${plan.clothingItemIds.length} item${plan.clothingItemIds.length != 1 ? 's' : ''} selected',
                  style: AppStyle.captionStatic,
                ),
                if (plan.notes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(plan.notes,
                      style: AppStyle.captionStatic,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppStyle.mutedGrey),
        ],
      ),
    );
  }

  Widget _emptyPlanCard(String msg, String btnLabel, VoidCallback onTap) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppStyle.lightBorder,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.add, color: AppStyle.mutedGrey, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(msg,
                style:
                    AppStyle.captionStatic.copyWith(color: AppStyle.mutedGrey)),
          ),
          TextButton(
            onPressed: onTap,
            child: Text(btnLabel,
                style: GoogleFonts.lato(
                    color: AppStyle.dustyPink,
                    fontWeight: FontWeight.w700,
                    fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _planTomorrowBanner() {
    return GestureDetector(
      onTap: widget.onPlanner,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppStyle.goldGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, color: Colors.white, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _tomorrowPlan != null
                        ? "Tomorrow's Outfit is Ready!"
                        : 'Plan Tomorrow\'s Outfit',
                    style: GoogleFonts.playfairDisplay(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _tomorrowPlan != null
                        ? _tomorrowPlan!.occasion
                        : 'Decide what to wear in advance',
                    style: GoogleFonts.lato(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _quickActionsGrid() {
    final actions = [
      _QuickAction(
          icon: Icons.add_a_photo_outlined,
          label: 'Add\nClothes',
          onTap: widget.onAddClothes),
      _QuickAction(
          icon: Icons.checkroom_outlined,
          label: 'My\nWardrobe',
          onTap: widget.onWardrobe),
      _QuickAction(
          icon: Icons.calendar_month_outlined,
          label: 'Outfit\nPlanner',
          onTap: widget.onPlanner),
      _QuickAction(
          icon: Icons.shuffle_outlined,
          label: 'Mix &\nMatch',
          onTap: widget.onMixMatch),
      _QuickAction(
          icon: Icons.wb_sunny_outlined,
          label: 'Weather\nTips',
          onTap: widget.onWeatherTap),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.1,
      children: actions.map((a) => _quickActionCard(a)).toList(),
    );
  }

  Widget _quickActionCard(_QuickAction action) {
    return GestureDetector(
      onTap: action.onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppStyle.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppStyle.lightShadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppStyle.lightPink,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(action.icon, color: AppStyle.dustyPink, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              action.label,
              style: GoogleFonts.lato(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppStyle.darkBrown),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _recentClothingRow() {
    return SizedBox(
      height: 90,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _recentItems.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (ctx, i) {
          final item = _recentItems[i];
          return GestureDetector(
            onTap: widget.onWardrobe,
            child: Column(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: AppStyle.lightPink,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: item.imagePath.isNotEmpty
                      ? ClothingItemImage(
                          item: item,
                          width: 60,
                          height: 60,
                          borderRadius: BorderRadius.circular(12),
                        )
                      : const Icon(Icons.checkroom,
                          color: AppStyle.dustyPink, size: 28),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 60,
                  child: Text(
                    item.name,
                    style: AppStyle.captionStatic.copyWith(fontSize: 10),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  _QuickAction({required this.icon, required this.label, required this.onTap});
}
