import 'package:flutter/material.dart';

import '../data/outfit_data.dart';
import '../models/outfit.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/fashion_image.dart';
import '../widgets/outfit_card.dart';
import 'outfit_details_screen.dart';

/// Favorites screen — shows saved sample outfits and wardrobe combinations.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _storage = LocalStorageService();
  List<String> _favoriteIds = [];
  List<Map<String, dynamic>> _wardrobeFavs = [];
  bool _showArchivedCombos = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load({bool forceSync = false}) async {
    try {
      await _storage.syncWithCloud(force: forceSync);
    } catch (_) {}
    final ids = await _storage.getFavoriteOutfitIds();
    final wfavs =
        await _storage.getWardrobeFavorites(archived: _showArchivedCombos);
    if (mounted) {
      setState(() {
        _favoriteIds = ids;
        _wardrobeFavs = wfavs;
      });
    }
  }

  Future<void> _removeFavorite(String id) async {
    await _storage.removeFavoriteOutfitId(id);
    setState(() => _favoriteIds.remove(id));
  }

  Future<void> _removeWardrobeFav(String id) async {
    try {
      await _storage.deleteWardrobeFavorite(id);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Combination permanently deleted.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete combination: $error')),
      );
    }
  }

  Future<void> _setArchived(String id, {required bool archived}) async {
    try {
      await _storage.setWardrobeFavoriteArchived(id, archived: archived);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            archived
                ? 'Combination moved to archive.'
                : 'Combination restored.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update combination: $error')),
      );
    }
  }

  List<Outfit> get _favoriteOutfits {
    return _favoriteIds
        .map((id) => OutfitData.getById(id))
        .whereType<Outfit>()
        .toList();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppStyle.warmCream,
        title: const Text('Favorites'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppStyle.dustyPink,
          unselectedLabelColor: AppStyle.mutedGrey,
          indicatorColor: AppStyle.dustyPink,
          tabs: [
            Tab(text: 'Outfits (${_favoriteOutfits.length})'),
            Tab(text: 'My Combos (${_wardrobeFavs.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOutfitFavorites(),
          _buildWardrobeFavorites(),
        ],
      ),
    );
  }

  Widget _buildOutfitFavorites() {
    final outfits = _favoriteOutfits;
    if (outfits.isEmpty) return _emptyState('No favorite outfits yet');

    return RefreshIndicator(
      onRefresh: () => _load(forceSync: true),
      color: AppStyle.dustyPink,
      child: GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.75,
      ),
      itemCount: outfits.length,
      itemBuilder: (ctx, i) {
        final outfit = outfits[i];
        return OutfitCard(
          outfit: outfit,
          isFavorite: true,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OutfitDetailsScreen(outfitId: outfit.id),
            ),
          ),
          onFavoriteToggle: () => _removeFavorite(outfit.id),
        );
      },
    ),
    );
  }

  Widget _buildWardrobeFavorites() {
    final isArchived = _showArchivedCombos;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Saved')),
              ButtonSegment(value: true, label: Text('Archived')),
            ],
            selected: {_showArchivedCombos},
            onSelectionChanged: (selection) {
              setState(() => _showArchivedCombos = selection.first);
              _load();
            },
          ),
        ),
        Expanded(child: _buildWardrobeComboList(isArchived: isArchived)),
      ],
    );
  }

  Widget _buildWardrobeComboList({required bool isArchived}) {
    if (_wardrobeFavs.isEmpty) {
      return _emptyState(
        isArchived ? 'No archived combinations' : 'No saved combinations yet',
        subtitle: isArchived
            ? 'Archived combinations will appear here.'
            : 'Use Mix & Match to create and save your own outfit combos',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _wardrobeFavs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final fav = _wardrobeFavs[i];
        final rawIds = fav['clothingItemIds'];
        final rawPaths = fav['imagePaths'];
        final imagePaths = rawPaths is List
            ? rawPaths.map((path) => path.toString()).toList()
            : <String>[];
        final ids = rawIds is List
            ? rawIds
                .map((e) => e.toString())
                .where((s) => s.isNotEmpty)
                .toList()
            : (rawIds is String && rawIds.isNotEmpty)
                ? rawIds.split(',')
                : <String>[];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppStyle.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: AppStyle.cardShadow,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppStyle.lightPink,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.checkroom,
                    color: AppStyle.dustyPink, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fav['name'] as String? ?? 'My Combination',
                      style: AppStyle.bodyStatic
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${ids.length} item${ids.length != 1 ? 's' : ''}',
                      style: AppStyle.captionStatic,
                    ),
                    if ((fav['notes'] as String? ?? '').isNotEmpty)
                      Text(
                        fav['notes'] as String,
                        style: AppStyle.captionStatic,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (imagePaths.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: imagePaths.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 5),
                          itemBuilder: (context, index) {
                            final path = imagePaths[index];
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: path.isEmpty
                                  ? Container(
                                      width: 34,
                                      height: 34,
                                      color: AppStyle.lightPink,
                                      child: const Icon(
                                        Icons.checkroom,
                                        size: 18,
                                        color: AppStyle.dustyPink,
                                      ),
                                    )
                                  : FashionImage(
                                      path: path,
                                      width: 34,
                                      height: 34,
                                    ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip:
                    isArchived ? 'Restore combination' : 'Archive combination',
                icon: Icon(
                  isArchived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                  color: AppStyle.dustyPink,
                  size: 22,
                ),
                onPressed: () => _setArchived(
                  fav['id'] as String,
                  archived: !isArchived,
                ),
              ),
              IconButton(
                tooltip: 'Delete permanently',
                icon: const Icon(Icons.delete_outline,
                    color: AppStyle.errorRed, size: 22),
                onPressed: () => _confirmDelete(fav['id'] as String),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Combination?'),
        content: const Text(
          'This combination will be permanently deleted and cannot be restored.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _removeWardrobeFav(id);
            },
            child: const Text('Delete permanently',
                style: TextStyle(color: AppStyle.errorRed)),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(String msg, {String? subtitle}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.favorite_outline,
                size: 72, color: AppStyle.lightBorder),
            const SizedBox(height: 20),
            Text(msg,
                style: AppStyle.heading3Static, textAlign: TextAlign.center),
            if (subtitle != null) ...[
              const SizedBox(height: 10),
              Text(subtitle,
                  style: AppStyle.captionStatic, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}
