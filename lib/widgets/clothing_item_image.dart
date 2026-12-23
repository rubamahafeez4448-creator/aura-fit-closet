import 'package:flutter/material.dart';

import '../models/clothing_item.dart';
import '../style/app_style.dart';
import 'fashion_image.dart';

class ClothingItemImage extends StatelessWidget {
  final ClothingItem item;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const ClothingItemImage({
    super.key,
    required this.item,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final path = item.imagePath;
    final image = path.isEmpty
        ? Container(
            width: width,
            height: height,
            color: AppStyle.lightPink,
            child: Icon(
              _iconForCategory(item.category),
              color: AppStyle.dustyPink,
              size: 30,
            ),
          )
        : FashionImage(
            path: path,
            width: width,
            height: height,
            fit: fit,
          );
    if (borderRadius == null) return image;
    return ClipRRect(borderRadius: borderRadius!, child: image);
  }

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'Shirts & Tops':
        return Icons.checkroom;
      case 'Kurtas & Kameez':
        return Icons.auto_awesome;
      case 'Shalwar & Trousers':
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
