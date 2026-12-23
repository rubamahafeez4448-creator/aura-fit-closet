import 'package:flutter/material.dart';

import '../style/app_style.dart';
import 'outfit_screen.dart';

/// Occasion screen — selectable cards that filter outfit suggestions.
class OccasionScreen extends StatelessWidget {
  const OccasionScreen({super.key});

  static const List<_OccasionItem> _occasions = [
    _OccasionItem(
      icon: Icons.school,
      label: 'University / College',
      subtitle: 'Comfortable & practical styles for campus',
      category: 'University',
      color: Color(0xFF7B9AC2),
    ),
    _OccasionItem(
      icon: Icons.coffee_outlined,
      label: 'Daily Casual',
      subtitle: 'Easy everyday outfits for any occasion',
      category: 'Casual',
      color: AppStyle.dustyPink,
    ),
    _OccasionItem(
      icon: Icons.business_center_outlined,
      label: 'Office / Formal',
      subtitle: 'Polished and professional looks',
      category: 'Office / Formal',
      color: Color(0xFF7A5230),
    ),
    _OccasionItem(
      icon: Icons.celebration_outlined,
      label: 'Party',
      subtitle: 'Glamorous and festive outfits',
      category: 'Party',
      color: Color(0xFF9B87B8),
    ),
    _OccasionItem(
      icon: Icons.favorite_outline,
      label: 'Wedding / Festive',
      subtitle: 'Traditional and occasion-special looks',
      category: 'Wedding / Festive',
      color: AppStyle.deepRose,
    ),
    _OccasionItem(
      icon: Icons.people_outline,
      label: 'Family Gathering',
      subtitle: 'Presentable and comfortable for family events',
      category: 'Eastern Wear',
      color: Color(0xFF8FAF88),
    ),
    _OccasionItem(
      icon: Icons.directions_walk_outlined,
      label: 'Outdoor Activities',
      subtitle: 'Active and durable for outdoor use',
      category: 'Western Wear',
      color: Color(0xFF6B7A3A),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: const Text('Choose an Occasion'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _occasions.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, i) => _occasionCard(ctx, _occasions[i]),
      ),
    );
  }

  Widget _occasionCard(BuildContext context, _OccasionItem item) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OutfitScreen(initialCategory: item.category),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppStyle.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppStyle.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: item.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.icon, color: item.color, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.label,
                      style: AppStyle.bodyStatic
                          .copyWith(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 3),
                  Text(item.subtitle,
                      style: AppStyle.captionStatic, maxLines: 2),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppStyle.mutedGrey),
          ],
        ),
      ),
    );
  }
}

class _OccasionItem {
  final IconData icon;
  final String label;
  final String subtitle;
  final String category;
  final Color color;

  const _OccasionItem({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.category,
    required this.color,
  });
}
