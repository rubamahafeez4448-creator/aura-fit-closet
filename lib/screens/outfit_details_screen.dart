import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/outfit_data.dart';
import '../models/outfit.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import 'create_outfit_plan_screen.dart';

/// Detailed view of a single outfit from the catalog.
class OutfitDetailsScreen extends StatefulWidget {
  final String outfitId;
  const OutfitDetailsScreen({super.key, required this.outfitId});

  @override
  State<OutfitDetailsScreen> createState() => _OutfitDetailsScreenState();
}

class _OutfitDetailsScreenState extends State<OutfitDetailsScreen> {
  final _storage = LocalStorageService();
  bool _isFavorite = false;
  bool _markingWorn = false;
  Outfit? _outfit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final outfit = OutfitData.getById(widget.outfitId);
    final fav = await _storage.isOutfitFavorite(widget.outfitId);
    if (mounted) {
      setState(() {
        _outfit = outfit;
        _isFavorite = fav;
      });
    }
  }

  Future<void> _toggleFavorite() async {
    if (_isFavorite) {
      await _storage.removeFavoriteOutfitId(widget.outfitId);
    } else {
      await _storage.addFavoriteOutfitId(widget.outfitId);
    }
    setState(() => _isFavorite = !_isFavorite);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isFavorite ? 'Added to Favorites!' : 'Removed from Favorites',
          style: GoogleFonts.lato(color: Colors.white),
        ),
        backgroundColor:
            _isFavorite ? AppStyle.successGreen : AppStyle.mutedGrey,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _markAsWorn() async {
    final outfit = _outfit;
    if (outfit == null || _markingWorn) return;
    setState(() => _markingWorn = true);
    try {
      await _storage.markWorn(
        title: outfit.name,
        imagePath: outfit.resolvedImage,
        source: 'catalog',
        sourceId: outfit.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added to your outfit history!',
            style: GoogleFonts.lato(color: Colors.white),
          ),
          backgroundColor: AppStyle.successGreen,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not record wear: $error'),
          backgroundColor: AppStyle.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _markingWorn = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_outfit == null) {
      return Scaffold(
        appBar: AppBar(backgroundColor: AppStyle.warmCream),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final outfit = _outfit!;
    final bgColor = Color(OutfitColorData.colorForOutfit(outfit.primaryColor));

    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      body: CustomScrollView(
        slivers: [
          // ─── Hero image ───────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: bgColor,
            foregroundColor: Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: bgColor),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 60),
                        Icon(Icons.checkroom, size: 80,
                            color: Colors.white.withValues(alpha: 0.7)),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            outfit.style,
                            style: GoogleFonts.lato(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                icon: Icon(
                  _isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: _isFavorite ? AppStyle.dustyPink : Colors.white,
                ),
                onPressed: _toggleFavorite,
              ),
            ],
          ),
          // ─── Details ──────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name & category
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(outfit.name, style: AppStyle.heading2Static),
                            const SizedBox(height: 4),
                            Text(outfit.category,
                                style: AppStyle.captionStatic),
                          ],
                        ),
                      ),
                      _pill(outfit.season),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(outfit.description, style: AppStyle.bodyStatic),
                  const SizedBox(height: 20),

                  // ─── Info chips ─────────────────────────────────────
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _infoPill(Icons.event, outfit.occasion),
                      _infoPill(Icons.wb_sunny_outlined, outfit.season),
                      _infoPill(Icons.cloud_outlined, outfit.weatherSuitability),
                      _infoPill(Icons.palette_outlined, outfit.primaryColor),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ─── Outfit breakdown ───────────────────────────────
                  Text('Outfit Breakdown', style: AppStyle.heading3Static),
                  const SizedBox(height: 12),
                  if (outfit.top.isNotEmpty)
                    _itemRow(Icons.checkroom, 'Top / Kurta', outfit.top),
                  if (outfit.bottom.isNotEmpty)
                    _itemRow(Icons.style, 'Bottom', outfit.bottom),
                  if (outfit.layer.isNotEmpty)
                    _itemRow(Icons.air, 'Layer / Dupatta', outfit.layer),
                  if (outfit.shoes.isNotEmpty)
                    _itemRow(Icons.directions_walk, 'Shoes', outfit.shoes),
                  if (outfit.accessories.isNotEmpty)
                    _itemRow(Icons.watch, 'Accessories', outfit.accessories),

                  if (outfit.whyCombinationWorks.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text('Why It Works', style: AppStyle.heading3Static),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppStyle.sageGreen,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        outfit.whyCombinationWorks,
                        style: AppStyle.bodyStatic.copyWith(height: 1.6),
                      ),
                    ),
                  ],

                  const SizedBox(height: 28),

                  // ─── Actions ─────────────────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: AppStyle.primaryButton,
                          icon: Icon(
                            _isFavorite
                                ? Icons.favorite
                                : Icons.favorite_border,
                            size: 18,
                          ),
                          label: Text(_isFavorite
                              ? 'Saved to Favorites'
                              : 'Add to Favorites'),
                          onPressed: _toggleFavorite,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: AppStyle.outlineButton,
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: const Text('Save to Planner'),
                          onPressed: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => CreateOutfitPlanScreen(
                                initialCatalogOutfitId: outfit.id,
                                initialOccasion: outfit.occasion,
                                initialSeason: outfit.season,
                              ),
                            ));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: AppStyle.outlineButton,
                          icon: _markingWorn
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : const Icon(Icons.checkroom_outlined, size: 18),
                          label: const Text('Mark as Worn'),
                          onPressed: _markingWorn ? null : _markAsWorn,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppStyle.lightPink,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: AppStyle.captionStatic
              .copyWith(color: AppStyle.dustyPink, fontWeight: FontWeight.w600)),
    );
  }

  Widget _infoPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppStyle.mutedGrey),
          const SizedBox(width: 5),
          Text(label,
              style: AppStyle.captionStatic
                  .copyWith(fontWeight: FontWeight.w600, color: AppStyle.darkBrown)),
        ],
      ),
    );
  }

  Widget _itemRow(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppStyle.dustyPink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: AppStyle.captionStatic
                        .copyWith(fontWeight: FontWeight.w700, color: AppStyle.darkBrown)),
                const SizedBox(height: 2),
                Text(value, style: AppStyle.bodyStatic),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
