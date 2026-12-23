import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/clothing_item.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/fashion_image.dart';
import 'add_clothes_screen.dart';

/// Detailed view of a single personal clothing item with edit and delete.
class ClothingDetailsScreen extends StatefulWidget {
  final String itemId;
  const ClothingDetailsScreen({super.key, required this.itemId});

  @override
  State<ClothingDetailsScreen> createState() => _ClothingDetailsScreenState();
}

class _ClothingDetailsScreenState extends State<ClothingDetailsScreen> {
  final _storage = LocalStorageService();
  ClothingItem? _item;
  bool _loading = true;
  bool _markingWorn = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final item = await _storage.getClothingItem(widget.itemId);
    if (mounted) {
      setState(() {
        _item = item;
        _loading = false;
      });
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Item?'),
        content: Text(
            'Are you sure you want to delete "${_item?.name}"? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete',
                style: TextStyle(color: AppStyle.errorRed)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _storage.deleteClothingItem(widget.itemId);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _markAsWorn() async {
    final item = _item;
    if (item == null || _markingWorn) return;
    setState(() => _markingWorn = true);
    try {
      await _storage.markWorn(
        title: item.name,
        imagePath: item.imagePath,
        source: 'wardrobe',
        sourceId: item.id,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Wear recorded.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not record wear: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _markingWorn = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: AppStyle.warmCream,
        appBar: AppBar(backgroundColor: AppStyle.warmCream),
        body: const Center(
            child: CircularProgressIndicator(color: AppStyle.dustyPink)),
      );
    }
    if (_item == null) {
      return Scaffold(
        backgroundColor: AppStyle.warmCream,
        appBar: AppBar(backgroundColor: AppStyle.warmCream, title: const Text('Not Found')),
        body: const Center(child: Text('Item not found')),
      );
    }
    final item = _item!;

    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: Text(item.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: AppStyle.darkBrown),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => AddClothesScreen(existingItem: item),
              ));
              _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppStyle.errorRed),
            onPressed: _delete,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Image ────────────────────────────────────────────────
            _buildImage(item),
            // ─── Details ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: AppStyle.heading2Static),
                  const SizedBox(height: 4),
                  Text(item.category,
                      style: AppStyle.captionStatic
                          .copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 20),
                  // Info rows
                  _infoRow(Icons.palette_outlined, 'Main Colour',
                      item.primaryColor),
                  if (item.secondaryColor.isNotEmpty)
                    _infoRow(Icons.palette, 'Secondary Colour',
                        item.secondaryColor),
                  _infoRow(
                      Icons.wb_sunny_outlined, 'Season', item.season),
                  _infoRow(
                    Icons.calendar_today_outlined,
                    'Date Added',
                    DateFormat('d MMM yyyy').format(item.dateAdded),
                  ),
                  _infoRow(Icons.repeat, 'Times worn', '${item.wearCount}'),
                  _infoRow(
                    Icons.history,
                    'Last worn',
                    item.lastWorn == null
                      ? 'Not worn yet'
                      : DateFormat('d MMM yyyy').format(item.lastWorn!),
                  ),
                  if (item.occasions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('Occasions', style: AppStyle.heading3Static),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: item.occasions
                          .map((o) => Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppStyle.lightPink,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(o,
                                    style: AppStyle.captionStatic.copyWith(
                                        color: AppStyle.darkBrown,
                                        fontWeight: FontWeight.w600)),
                              ))
                          .toList(),
                    ),
                  ],
                  if (item.notes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('Notes', style: AppStyle.heading3Static),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppStyle.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppStyle.lightBorder),
                      ),
                      child: Text(item.notes, style: AppStyle.bodyStatic),
                    ),
                  ],
                  const SizedBox(height: 30),
                  // Edit button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: AppStyle.primaryButton,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit Item'),
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => AddClothesScreen(existingItem: item),
                        ));
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: AppStyle.outlineButton,
                      icon: _markingWorn
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.checkroom_outlined, size: 18),
                      label: const Text('Mark as Worn'),
                      onPressed: _markingWorn ? null : _markAsWorn,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppStyle.errorRed,
                        side: const BorderSide(color: AppStyle.errorRed),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete Item',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      onPressed: _delete,
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(ClothingItem item) {
    if (item.imagePath.isNotEmpty) {
      return FashionImage(
        path: item.imagePath,
        height: 300,
        width: double.infinity,
        fit: BoxFit.cover,
      );
    }
    return Container(
      height: 260,
      width: double.infinity,
      color: AppStyle.lightPink,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.checkroom, size: 80, color: AppStyle.dustyPink),
            const SizedBox(height: 8),
            Text(item.category,
                style: AppStyle.captionStatic.copyWith(
                    color: AppStyle.dustyPink, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppStyle.dustyPink),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: AppStyle.captionStatic
                      .copyWith(fontWeight: FontWeight.w700, color: AppStyle.darkBrown)),
              Text(value, style: AppStyle.bodyStatic),
            ],
          ),
        ],
      ),
    );
  }
}
