import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/outfit_data.dart';
import '../models/outfit.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/outfit_card.dart';
import 'outfit_details_screen.dart';

/// Outfit suggestions catalog screen with category filters.
class OutfitScreen extends StatefulWidget {
  final String? initialCategory;
  const OutfitScreen({super.key, this.initialCategory});

  @override
  State<OutfitScreen> createState() => _OutfitScreenState();
}

class _OutfitScreenState extends State<OutfitScreen> {
  String _selectedCategory = 'All';
  List<String> _favoriteIds = [];
  final _storage = LocalStorageService();

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory ?? 'All';
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final ids = await _storage.getFavoriteOutfitIds();
    if (mounted) setState(() => _favoriteIds = ids);
  }

  Future<void> _toggleFavorite(String outfitId) async {
    if (_favoriteIds.contains(outfitId)) {
      await _storage.removeFavoriteOutfitId(outfitId);
      _favoriteIds.remove(outfitId);
    } else {
      await _storage.addFavoriteOutfitId(outfitId);
      _favoriteIds.add(outfitId);
    }
    setState(() {});
  }

  List<Outfit> get _filteredOutfits =>
      OutfitData.getByCategory(_selectedCategory);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        title: const Text('Outfit Suggestions'),
        backgroundColor: AppStyle.warmCream,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── Category filter chips ─────────────────────────────────────
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: Outfit.categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final cat = Outfit.categories[i];
                final selected = cat == _selectedCategory;
                return FilterChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                  backgroundColor: AppStyle.white,
                  selectedColor: AppStyle.dustyPink,
                  labelStyle: GoogleFonts.lato(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppStyle.darkBrown,
                  ),
                  side: BorderSide(
                      color: selected ? AppStyle.dustyPink : AppStyle.lightBorder),
                  checkmarkColor: Colors.white,
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          // Count
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '${_filteredOutfits.length} outfits',
              style: AppStyle.captionStatic,
            ),
          ),
          const SizedBox(height: 8),
          // ─── Grid ──────────────────────────────────────────────────────
          Expanded(
            child: _filteredOutfits.isEmpty
                ? _emptyState()
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.75,
                    ),
                    itemCount: _filteredOutfits.length,
                    itemBuilder: (ctx, i) {
                      final outfit = _filteredOutfits[i];
                      return OutfitCard(
                        outfit: outfit,
                        isFavorite: _favoriteIds.contains(outfit.id),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  OutfitDetailsScreen(outfitId: outfit.id),
                            ),
                          );
                        },
                        onFavoriteToggle: () => _toggleFavorite(outfit.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.search_off, size: 64, color: AppStyle.lightBorder),
          const SizedBox(height: 16),
          Text('No outfits in this category', style: AppStyle.heading3Static),
          const SizedBox(height: 8),
          Text('Try selecting a different category',
              style: AppStyle.captionStatic),
        ],
      ),
    );
  }
}
