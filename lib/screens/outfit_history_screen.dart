import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/fashion_image.dart';

class OutfitHistoryScreen extends StatefulWidget {
  const OutfitHistoryScreen({super.key});

  @override
  State<OutfitHistoryScreen> createState() => _OutfitHistoryScreenState();
}

class _OutfitHistoryScreenState extends State<OutfitHistoryScreen> {
  final _storage = LocalStorageService();
  List<dynamic> _history = [];
  Map<String, int> _counts = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final history = await _storage.getWearHistory();
    final counts = <String, int>{};
    for (final h in history) {
      final key = h.sourceId.isEmpty ? h.title : h.sourceId;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    if (!mounted) return;
    setState(() {
      _history = history;
      _counts = counts;
    });
  }

  @override
  Widget build(BuildContext context) {
    final frequent = _counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: const Text('Outfit History'),
      ),
      body: _history.isEmpty
          ? Center(
              child: Text(
                'No worn outfits yet.\nOpen an outfit and tap Mark as Worn.',
                style: AppStyle.captionStatic,
                textAlign: TextAlign.center,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Total wearing count: ${_history.length}',
                    style: AppStyle.heading3Static),
                const SizedBox(height: 12),
                if (frequent.isNotEmpty) ...[
                  Text('Frequently worn', style: AppStyle.bodyBold(context)),
                  const SizedBox(height: 8),
                  ...frequent.take(3).map((e) => Text(
                        '${e.key}  •  ${e.value} times',
                        style: AppStyle.captionStatic,
                      )),
                  const SizedBox(height: 16),
                ],
                Text('Previous outfits', style: AppStyle.heading3Static),
                const SizedBox(height: 8),
                ..._history.map((h) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppStyle.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: AppStyle.lightShadow,
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: FashionImage(
                            path: h.imagePath,
                            width: 64,
                            height: 64,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(h.title,
                                  style: AppStyle.bodyStatic
                                      .copyWith(fontWeight: FontWeight.w700)),
                              Text(
                                DateFormat('EEE, d MMM yyyy').format(h.wornAt),
                                style: AppStyle.captionStatic,
                              ),
                              Text(
                                'Worn ${_counts[h.sourceId.isEmpty ? h.title : h.sourceId] ?? 1} time(s)',
                                style: AppStyle.captionStatic,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
