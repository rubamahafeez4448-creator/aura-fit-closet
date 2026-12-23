import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../models/planned_outfit.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import 'create_outfit_plan_screen.dart';

/// Outfit Planner screen — shows all planned outfits organized by date.
class OutfitPlannerScreen extends StatefulWidget {
  const OutfitPlannerScreen({super.key});

  @override
  State<OutfitPlannerScreen> createState() => _OutfitPlannerScreenState();
}

class _OutfitPlannerScreenState extends State<OutfitPlannerScreen> {
  final _storage = LocalStorageService();
  List<PlannedOutfit> _plans = [];
  bool _loading = true;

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
    final plans = await _storage.getAllPlannedOutfits();
    if (mounted) {
      setState(() {
        _plans = plans;
        _loading = false;
      });
    }
  }

  Future<void> _deletePlan(PlannedOutfit plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Plan?'),
        content: Text(
            'Remove the outfit plan for ${DateFormat('d MMM yyyy').format(plan.plannedDate)}?'),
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
    if (confirmed == true) {
      await _storage.deletePlannedOutfit(plan.id);
      _load();
    }
  }

  List<PlannedOutfit> get _upcomingPlans {
    final today = DateTime.now();
    return _plans
        .where((p) => !DateTime(
                p.plannedDate.year, p.plannedDate.month, p.plannedDate.day)
            .isBefore(DateTime(today.year, today.month, today.day)))
        .toList();
  }

  List<PlannedOutfit> get _pastPlans {
    final today = DateTime.now();
    return _plans
        .where((p) =>
            DateTime(p.plannedDate.year, p.plannedDate.month, p.plannedDate.day)
                .isBefore(DateTime(today.year, today.month, today.day)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppStyle.warmCream,
        title: const Text('Outfit Planner'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'planner_add_fab',
        backgroundColor: AppStyle.dustyPink,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Plan an Outfit',
            style: TextStyle(fontWeight: FontWeight.w700)),
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CreateOutfitPlanScreen()),
          );
          _load();
        },
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppStyle.dustyPink))
          : _plans.isEmpty
              ? _emptyState()
              : RefreshIndicator(
                  onRefresh: () => _load(forceSync: true),
                  color: AppStyle.dustyPink,
                  child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ─── Today & tomorrow highlights ─────────────
                            _highlightSection(),
                            const SizedBox(height: 24),
                            // ─── Upcoming plans ───────────────────────────
                            if (_upcomingPlans.isNotEmpty) ...[
                              Text('Upcoming Plans',
                                  style: AppStyle.heading3Static),
                              const SizedBox(height: 12),
                              ..._upcomingPlans
                                  .map((p) => _planCard(p, upcoming: true)),
                            ],
                            // ─── Past plans ───────────────────────────────
                            if (_pastPlans.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text('Past Plans',
                                  style: AppStyle.heading3Static
                                      .copyWith(color: AppStyle.mutedGrey)),
                              const SizedBox(height: 12),
                              ..._pastPlans
                                  .map((p) => _planCard(p, upcoming: false)),
                            ],
                            const SizedBox(height: 100),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                ),
    );
  }

  Widget _highlightSection() {
    PlannedOutfit? todayPlan;
    PlannedOutfit? tomorrowPlan;
    for (final p in _plans) {
      if (p.isToday) todayPlan = p;
      if (p.isTomorrow) tomorrowPlan = p;
    }
    if (todayPlan == null && tomorrowPlan == null)
      return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (todayPlan != null) ...[
          _highlightCard(todayPlan, "Today's Outfit"),
          const SizedBox(height: 12),
        ],
        if (tomorrowPlan != null)
          _highlightCard(tomorrowPlan, "Tomorrow's Outfit is Ready!"),
      ],
    );
  }

  Widget _highlightCard(PlannedOutfit plan, String badge) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppStyle.goldGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppStyle.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(badge,
              style: GoogleFonts.lato(
                  color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
          const SizedBox(height: 4),
          Text(plan.occasion,
              style: GoogleFonts.playfairDisplay(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            '${plan.clothingItemIds.length} item${plan.clothingItemIds.length != 1 ? 's' : ''} selected  •  ${DateFormat('EEEE, d MMM').format(plan.plannedDate)}',
            style: GoogleFonts.lato(
                color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
          ),
          if (plan.notes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(plan.notes,
                style: GoogleFonts.lato(
                    color: Colors.white.withValues(alpha: 0.75), fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
  }

  Widget _planCard(PlannedOutfit plan, {required bool upcoming}) {
    return GestureDetector(
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CreateOutfitPlanScreen(existingPlan: plan),
          ),
        );
        _load();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppStyle.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppStyle.lightShadow,
          border: Border.all(
            color: plan.isToday || plan.isTomorrow
                ? AppStyle.dustyPink.withValues(alpha: 0.3)
                : AppStyle.lightBorder,
          ),
        ),
        child: Row(
          children: [
            // Date block
            Container(
              width: 52,
              height: 56,
              decoration: BoxDecoration(
                color: upcoming ? AppStyle.lightPink : AppStyle.lightBorder,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('dd').format(plan.plannedDate),
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: upcoming ? AppStyle.dustyPink : AppStyle.mutedGrey,
                    ),
                  ),
                  Text(
                    DateFormat('MMM').format(plan.plannedDate).toUpperCase(),
                    style: GoogleFonts.lato(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: upcoming ? AppStyle.dustyPink : AppStyle.mutedGrey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(plan.occasion,
                      style: AppStyle.bodyStatic
                          .copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    '${plan.clothingItemIds.length} item${plan.clothingItemIds.length != 1 ? 's' : ''}',
                    style: AppStyle.captionStatic,
                  ),
                  if (plan.notes.isNotEmpty)
                    Text(plan.notes,
                        style: AppStyle.captionStatic,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  color: AppStyle.errorRed, size: 20),
              onPressed: () => _deletePlan(plan),
            ),
            const Icon(Icons.chevron_right,
                color: AppStyle.mutedGrey, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.calendar_today_outlined,
                size: 72, color: AppStyle.lightBorder),
            const SizedBox(height: 20),
            Text('No outfit plans yet', style: AppStyle.heading3Static),
            const SizedBox(height: 10),
            Text(
              'Plan what to wear tomorrow or any future date\nusing clothes from your wardrobe',
              style: AppStyle.captionStatic,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              style: AppStyle.primaryButton,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Plan Your First Outfit'),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const CreateOutfitPlanScreen()),
                );
                _load();
              },
            ),
          ],
        ),
      ),
    );
  }
}
