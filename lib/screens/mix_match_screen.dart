import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/mix_match_data.dart';
import '../models/clothing_item.dart';
import '../services/local_storage_service.dart';
import '../services/wardrobe_recommendation_service.dart';
import '../style/app_style.dart';
import '../widgets/clothing_item_image.dart';

class MixMatchScreen extends StatefulWidget {
  const MixMatchScreen({super.key});

  @override
  State<MixMatchScreen> createState() => _MixMatchScreenState();
}

class _MixMatchScreenState extends State<MixMatchScreen> {
  final _storage = LocalStorageService();
  List<ClothingItem> _items = [];
  List<WardrobeLook> _looks = [];
  final Set<String> _selectedIds = {};
  String _category = 'All';
  bool _loading = true;
  bool _saving = false;

  // Swipeable Mix & Match controllers & indices
  late final PageController _topPageCtrl;
  late final PageController _bottomPageCtrl;
  late final PageController _shoesPageCtrl;
  int _topIndex = 0;
  int _bottomIndex = 0;
  int _shoesIndex = 0;

  @override
  void initState() {
    super.initState();
    _topPageCtrl = PageController(viewportFraction: 0.78);
    _bottomPageCtrl = PageController(viewportFraction: 0.78);
    _shoesPageCtrl = PageController(viewportFraction: 0.78);
    _loadItems();
  }

  @override
  void dispose() {
    _topPageCtrl.dispose();
    _bottomPageCtrl.dispose();
    _shoesPageCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    try {
      final items = await _storage.getAllClothingItems();
      if (!mounted) return;
      setState(() {
        _items = items;
        _selectedIds
          ..clear()
          ..addAll(items.map((item) => item.id));
        _looks = WardrobeRecommendationService.generateAutoCombinations(items);
        _topIndex = 0;
        _bottomIndex = 0;
        _shoesIndex = 0;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('Could not load your wardrobe: $error');
    }
  }

  List<ClothingItem> get _selectedItems =>
      _items.where((item) => _selectedIds.contains(item.id)).toList();

  List<ClothingItem> get _topOptions {
    final userTops =
        _items.where(WardrobeRecommendationService.isTop).toList();
    final catalogTops = MixMatchData.catalogPieces
        .where(WardrobeRecommendationService.isTop)
        .toList();
    return [...userTops, ...catalogTops];
  }

  List<ClothingItem> get _bottomOptions {
    final userBottoms =
        _items.where(WardrobeRecommendationService.isBottom).toList();
    final catalogBottoms = MixMatchData.catalogPieces
        .where(WardrobeRecommendationService.isBottom)
        .toList();
    return [...userBottoms, ...catalogBottoms];
  }

  List<ClothingItem> get _shoesOptions {
    final userShoes =
        _items.where(WardrobeRecommendationService.isShoes).toList();
    final catalogShoes = MixMatchData.catalogPieces
        .where(WardrobeRecommendationService.isShoes)
        .toList();
    return [...userShoes, ...catalogShoes];
  }

  List<String> get _categories => [
        'All',
        ...ClothingItem.categories.where(
          (category) => _items.any((item) => item.category == category),
        ),
      ];

  void _generateLooks() {
    setState(() {
      _looks = WardrobeRecommendationService.generateAutoCombinations(
        _selectedItems,
      );
    });
  }

  Future<void> _saveLook(WardrobeLook look) async {
    setState(() => _saving = true);
    try {
      await _storage.saveWardrobeFavorite(
        id: const Uuid().v4(),
        name: look.name,
        clothingItemIds: look.items.map((item) => item.id).toList(),
        imagePaths: look.items.map((item) => item.imagePath).toList(),
        notes: look.reason.isNotEmpty
            ? look.reason
            : 'Created with Mix & Match',
      );
      if (mounted) _showMessage('Outfit saved to your favorites.');
    } catch (error) {
      if (mounted) _showMessage('Could not save this look: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveSwipedOutfit() async {
    final tops = _topOptions;
    final bottoms = _bottomOptions;
    final shoes = _shoesOptions;
    if (tops.isEmpty || bottoms.isEmpty || shoes.isEmpty) return;

    final top = tops[_topIndex.clamp(0, tops.length - 1)];
    final bottom = bottoms[_bottomIndex.clamp(0, bottoms.length - 1)];
    final shoe = shoes[_shoesIndex.clamp(0, shoes.length - 1)];

    await _saveLook(
      WardrobeLook(
        [top, bottom, shoe],
        reason: 'Built with Swipe Mix & Match',
        usesCatalogItems: top.isDemo || bottom.isDemo || shoe.isDemo,
      ),
    );
  }

  Future<void> _markLookWorn(WardrobeLook look) async {
    setState(() => _saving = true);
    try {
      for (final item in look.items) {
        await _storage.markWorn(
          title: item.name,
          imagePath: item.imagePath,
          source: item.isDemo ? 'catalog' : 'wardrobe',
          sourceId: item.id,
        );
      }
      if (mounted) {
        _showMessage('Wear history updated.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not update wear history: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: const Text('Mix & Match'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppStyle.dustyPink),
            )
          : _buildWardrobeBuilder(),
    );
  }

  Widget _buildWardrobeBuilder() {
    final tops = _topOptions;
    final bottoms = _bottomOptions;
    final shoes = _shoesOptions;
    final selectedTop =
        tops.isEmpty ? null : tops[_topIndex.clamp(0, tops.length - 1)];
    final selectedBottom = bottoms.isEmpty
        ? null
        : bottoms[_bottomIndex.clamp(0, bottoms.length - 1)];
    final selectedShoe =
        shoes.isEmpty ? null : shoes[_shoesIndex.clamp(0, shoes.length - 1)];

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppStyle.goldGradient,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Swipe & Build Your Outfit',
                    style: AppStyle.heading3Static
                        .copyWith(color: AppStyle.onGold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Swipe tops, bottoms, and shoes to mix your wardrobe with app pieces and save your favorite combinations.',
                    style: AppStyle.bodyStatic.copyWith(color: AppStyle.onGold),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ─── Swipeable Tops, Bottoms, Shoes ─────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _swipeSlotRow(
                  label: 'Tops',
                  items: tops,
                  controller: _topPageCtrl,
                  currentIndex: _topIndex,
                  onChanged: (idx) => setState(() => _topIndex = idx),
                ),
                const SizedBox(height: 12),
                _swipeSlotRow(
                  label: 'Bottoms',
                  items: bottoms,
                  controller: _bottomPageCtrl,
                  currentIndex: _bottomIndex,
                  onChanged: (idx) => setState(() => _bottomIndex = idx),
                ),
                const SizedBox(height: 12),
                _swipeSlotRow(
                  label: 'Shoes',
                  items: shoes,
                  controller: _shoesPageCtrl,
                  currentIndex: _shoesIndex,
                  onChanged: (idx) => setState(() => _shoesIndex = idx),
                ),
                if (selectedTop != null &&
                    selectedBottom != null &&
                    selectedShoe != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppStyle.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppStyle.dustyPink.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Selected Combination',
                            style: AppStyle.captionStatic),
                        const SizedBox(height: 4),
                        Text(
                          '${selectedTop.name} + ${selectedBottom.name} + ${selectedShoe.name}',
                          style: AppStyle.bodyStatic
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: AppStyle.primaryButton,
                            onPressed: _saving ? null : _saveSwipedOutfit,
                            icon: const Icon(Icons.favorite_outline, size: 18),
                            label: const Text('Save Swiped Outfit'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        if (_items.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SizedBox(
              height: 54,
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                scrollDirection: Axis.horizontal,
                children: _categories.map((category) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Your wardrobe pieces (${_selectedIds.length} selected)',
                style: AppStyle.heading3Static,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final visible = _category == 'All'
                      ? _items
                      : _items
                          .where((item) => item.category == _category)
                          .toList();
                  return _itemTile(visible[index]);
                },
                childCount: _category == 'All'
                    ? _items.length
                    : _items
                        .where((item) => item.category == _category)
                        .length,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.82,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: AppStyle.primaryButton,
                  onPressed: _generateLooks,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Generate Auto Combinations'),
                ),
              ),
            ),
          ),
        ],

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
            child: Text(
              'Auto Outfit Combinations',
              style: AppStyle.heading3Static,
            ),
          ),
        ),
        if (_looks.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Text(
                'Select at least one top and one bottom, or a dress / suit, to build a look.',
                style: AppStyle.bodyStatic,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _lookCard(_looks[index]),
                childCount: _looks.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _swipeSlotRow({
    required String label,
    required List<ClothingItem> items,
    required PageController controller,
    required int currentIndex,
    required ValueChanged<int> onChanged,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    final safeIdx = currentIndex.clamp(0, items.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppStyle.heading3Static),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous $label',
                  visualDensity: VisualDensity.compact,
                  onPressed: safeIdx > 0
                      ? () => controller.previousPage(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          )
                      : null,
                  icon: const Icon(Icons.chevron_left, size: 22),
                ),
                Text(
                  '${safeIdx + 1}/${items.length}',
                  style: AppStyle.captionStatic,
                ),
                IconButton(
                  tooltip: 'Next $label',
                  visualDensity: VisualDensity.compact,
                  onPressed: safeIdx < items.length - 1
                      ? () => controller.nextPage(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          )
                      : null,
                  icon: const Icon(Icons.chevron_right, size: 22),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 118,
          child: PageView.builder(
            controller: controller,
            itemCount: items.length,
            onPageChanged: onChanged,
            itemBuilder: (context, index) {
              final item = items[index];
              final isCurrent = index == safeIdx;
              return Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppStyle.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        isCurrent ? AppStyle.dustyPink : AppStyle.lightBorder,
                    width: isCurrent ? 1.8 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    ClothingItemImage(
                      item: item,
                      width: 82,
                      height: 94,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppStyle.bodyStatic
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${item.primaryColor} · ${item.category}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppStyle.captionStatic,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.isDemo ? 'App Catalog' : 'My Wardrobe',
                            style: AppStyle.captionStatic.copyWith(
                              color: AppStyle.dustyPink,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _itemTile(ClothingItem item) {
    final selected = _selectedIds.contains(item.id);
    return GestureDetector(
      onTap: () => setState(() {
        if (selected) {
          _selectedIds.remove(item.id);
        } else {
          _selectedIds.add(item.id);
        }
      }),
      child: Container(
        decoration: BoxDecoration(
          color: AppStyle.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppStyle.dustyPink : AppStyle.lightBorder,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClothingItemImage(item: item),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: selected ? AppStyle.dustyPink : Colors.white,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyle.bodyStatic
                          .copyWith(fontWeight: FontWeight.w700)),
                  Text(item.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyle.captionStatic),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lookCard(WardrobeLook look) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(look.name,
              style: AppStyle.bodyStatic.copyWith(fontWeight: FontWeight.w700)),
          if (look.reason.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(look.reason, style: AppStyle.captionStatic),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 74,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: look.items.length,
              separatorBuilder: (_, __) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.add, color: AppStyle.mutedGrey, size: 18),
              ),
              itemBuilder: (context, index) {
                final item = look.items[index];
                return Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ClothingItemImage(
                        item: item,
                        width: 48,
                        height: 48,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      width: 64,
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppStyle.captionStatic.copyWith(fontSize: 10),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: _saving ? null : () => _markLookWorn(look),
                  icon: const Icon(Icons.checkroom_outlined, size: 18),
                  label: const Text('Wore this'),
                ),
                TextButton.icon(
                  onPressed: _saving ? null : () => _saveLook(look),
                  icon: const Icon(Icons.favorite_border, size: 18),
                  label: const Text('Save look'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
