import 'package:flutter/material.dart';

import '../models/clothing_item.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/clothing_card.dart';
import 'clothing_details_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _storage = LocalStorageService();
  final _searchCtrl = TextEditingController();
  List<ClothingItem> _results = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    setState(() {
      _query = query;
      _loading = true;
    });
    final items = query.trim().isEmpty
        ? await _storage.getAllClothingItems()
        : await _storage.searchClothingItems(query);
    if (!mounted) return;
    setState(() {
      _results = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: const Text('Search'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: AppStyle.inputDecoration(
                label: 'Search your wardrobe by item or occasion',
                prefixIcon: Icons.search,
                suffix: _query.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          _searchCtrl.clear();
                          _runSearch('');
                        },
                        child: const Icon(Icons.close,
                            size: 18, color: AppStyle.mutedGrey),
                      )
                    : null,
              ),
              onChanged: _runSearch,
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppStyle.dustyPink),
                  )
                : _results.isEmpty
                    ? Center(
                        child: Text(
                          _query.trim().isEmpty
                              ? 'Your wardrobe is empty.'
                              : 'No matching items found.',
                          style: AppStyle.captionStatic,
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.72,
                        ),
                        itemCount: _results.length,
                        itemBuilder: (ctx, i) {
                          final item = _results[i];
                          return ClothingCard(
                            item: item,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ClothingDetailsScreen(itemId: item.id),
                                ),
                              );
                              _runSearch(_query);
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
