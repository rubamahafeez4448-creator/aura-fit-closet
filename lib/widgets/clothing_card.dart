import 'package:flutter/material.dart';

import '../models/clothing_item.dart';
import '../style/app_style.dart';
import 'fashion_image.dart';

/// A card widget for displaying a personal wardrobe clothing item.
class ClothingCard extends StatelessWidget {
  final ClothingItem item;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const ClothingCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppStyle.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Image ─────────────────────────────────────────────────────
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(14)),
              child: _buildImage(),
            ),
            // ─── Details ───────────────────────────────────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: AppStyle.bodyStatic.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppStyle.darkBrown,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.category,
                      style: AppStyle.captionStatic,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        _colorDot(item.primaryColor),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.primaryColor,
                            style:
                                AppStyle.captionStatic.copyWith(fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage() {
    if (item.imagePath.isEmpty) {
      return Container(
        height: 120,
        width: double.infinity,
        color: AppStyle.lightPink,
        child: Icon(
          _iconForCategory(item.category),
          size: 42,
          color: AppStyle.dustyPink,
        ),
      );
    }
    return SizedBox(
      height: 120,
      width: double.infinity,
      child: FashionImage(
        path: item.imagePath,
        height: 120,
        width: double.infinity,
      ),
    );
  }

  Widget _colorDot(String colorName) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _colorFromName(colorName),
        border: Border.all(color: AppStyle.lightBorder, width: 0.5),
      ),
    );
  }

  Color _colorFromName(String name) {
    final map = <String, Color>{
      'White': Colors.white,
      'Black': const Color(0xFF2C2C2C),
      'Navy Blue': const Color(0xFF283E6B),
      'Royal Blue': const Color(0xFF2645A0),
      'Sky Blue': const Color(0xFF87CEEB),
      'Red': const Color(0xFFB03030),
      'Maroon': const Color(0xFF6B2737),
      'Pink': const Color(0xFFE88FAA),
      'Dusty Pink': const Color(0xFFD9A6A0),
      'Peach': const Color(0xFFE8A87C),
      'Yellow': const Color(0xFFE8C642),
      'Mustard': const Color(0xFFD4A017),
      'Orange': const Color(0xFFE07830),
      'Coral': const Color(0xFFE87060),
      'Green': const Color(0xFF4A8050),
      'Olive': const Color(0xFF6B7A3A),
      'Mint': const Color(0xFF80C9B0),
      'Sage': const Color(0xFF8FAF88),
      'Purple': const Color(0xFF6A4080),
      'Lavender': const Color(0xFF9B87B8),
      'Lilac': const Color(0xFFB28DC5),
      'Brown': const Color(0xFF7A5230),
      'Beige': const Color(0xFFD4B99A),
      'Cream': const Color(0xFFF5EDD8),
      'Camel': const Color(0xFFC19A6B),
      'Grey': const Color(0xFF888888),
      'Charcoal': const Color(0xFF404040),
      'Silver': const Color(0xFFB0B0B0),
      'Gold': const Color(0xFFD4A845),
      'Multi-colour': AppStyle.dustyPink,
    };
    return map[name] ?? AppStyle.lightBorder;
  }

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'Shirts & Tops':
        return Icons.checkroom;
      case 'Kurtas & Kameez':
        return Icons.auto_awesome;
      case 'Shalwar & Trousers':
        return Icons.style;
      case 'Jeans':
        return Icons.style;
      case 'Dresses':
        return Icons.accessibility_new;
      case 'Suits & Formal Wear':
        return Icons.business_center;
      case 'Dupattas & Scarves':
        return Icons.air;
      case 'Sweaters & Jackets':
        return Icons.dry_cleaning;
      case 'Shoes & Sandals':
        return Icons.directions_walk;
      case 'Bags':
        return Icons.shopping_bag;
      case 'Accessories':
        return Icons.watch;
      default:
        return Icons.checkroom;
    }
  }
}
