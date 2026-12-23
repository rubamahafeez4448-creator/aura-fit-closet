import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/clothing_item.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/clothing_card.dart';
import 'add_clothes_screen.dart';
import 'clothing_details_screen.dart';

/// My Wardrobe screen — shows the user's personal clothing items.
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  final _storage = LocalStorageService();
  List<ClothingItem> _allItems = [];
  List<ClothingItem> _displayedItems = [];
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load({bool forceSync = false}) async {
    setState(() => _loading = true);
    try {
      await _storage.syncWithCloud(force: forceSync);
    } catch (_) {}
    final items = await _storage.getAllClothingItems();
    if (mounted) {
      setState(() {
        _allItems = items;
        _applyFilters();
        _loading = false;
      });
    }
  }

  void _applyFilters() {
    List<ClothingItem> result = List.from(_allItems);
    if (_selectedCategory != 'All') {
      result = result.where((i) => i.category == _selectedCategory).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result
          .where((i) =>
              i.name.toLowerCase().contains(q) ||
              i.category.toLowerCase().contains(q) ||
              i.primaryColor.toLowerCase().contains(q))
          .toList();
    }
    _displayedItems = result;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppStyle.warmCream,
        title: const Text('My Wardrobe'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              '${_allItems.length} items',
              style: AppStyle.captionStatic,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'wardrobe_add_fab',
        backgroundColor: AppStyle.dustyPink,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Clothes',
            style: TextStyle(fontWeight: FontWeight.w700)),
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AddClothesScreen()),
          );
          _load();
        },
      ),
      body: Column(
        children: [
          // ─── Search bar ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: AppStyle.inputDecoration(
                label: 'Search your wardrobe',
                prefixIcon: Icons.search,
                suffix: _searchQuery.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          _searchCtrl.clear();
                          setState(() {
                            _searchQuery = '';
                            _applyFilters();
                          });
                        },
                        child: const Icon(Icons.close,
                            size: 18, color: AppStyle.mutedGrey),
                      )
                    : null,
              ),
              onChanged: (v) => setState(() {
                _searchQuery = v;
                _applyFilters();
              }),
            ),
          ),
          // ─── Category filter chips ─────────────────────────────────────
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: ['All', ...ClothingItem.categories].length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final cats = ['All', ...ClothingItem.categories];
                final cat = cats[i];
                final selected = cat == _selectedCategory;
                return FilterChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _selectedCategory = cat;
                    _applyFilters();
                  }),
                  backgroundColor: AppStyle.white,
                  selectedColor: AppStyle.dustyPink,
                  labelStyle: GoogleFonts.lato(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppStyle.darkBrown,
                  ),
                  side: BorderSide(
                      color:
                          selected ? AppStyle.dustyPink : AppStyle.lightBorder),
                  checkmarkColor: Colors.white,
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          // ─── Item count ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${_displayedItems.length} item${_displayedItems.length != 1 ? 's' : ''}',
                style: AppStyle.captionStatic,
              ),
            ),
          ),
          const SizedBox(height: 6),
          // ─── Grid / empty state ─────────────────────────────────────────
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppStyle.dustyPink))
                : _displayedItems.isEmpty
                    ? _emptyState()
                    : RefreshIndicator(
                        onRefresh: () => _load(forceSync: true),
                        color: AppStyle.dustyPink,
                        child: GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.72,
                          ),
                          itemCount: _displayedItems.length,
                          itemBuilder: (ctx, i) {
                            final item = _displayedItems[i];
                            return ClothingCard(
                              item: item,
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ClothingDetailsScreen(itemId: item.id),
                                  ),
                                );
                                _load();
                              },
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    final hasSearch = _searchQuery.isNotEmpty ||
        _selectedCategory != 'All';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasSearch ? Icons.search_off : Icons.checkroom_outlined,
              size: 72,
              color: AppStyle.lightBorder,
            ),
            const SizedBox(height: 20),
            Text(
              hasSearch
                  ? 'No items match your search'
                  : 'Your wardrobe is empty',
              style: AppStyle.heading3Static,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              hasSearch
                  ? 'Try a different search term or category'
                  : 'Tap the + button below to start\nadding your clothes',
              style: AppStyle.captionStatic,
              textAlign: TextAlign.center,
            ),
            if (!hasSearch) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: AppStyle.primaryButton,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Your First Item'),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddClothesScreen()),
                  );
                  _load();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
