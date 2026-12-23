import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../models/clothing_item.dart';
import '../models/planned_outfit.dart';
import '../services/local_storage_service.dart';
import '../services/notification_service.dart';
import '../style/app_style.dart';
import '../widgets/fashion_image.dart';

/// Screen to create or edit an outfit plan for a specific date.
class CreateOutfitPlanScreen extends StatefulWidget {
  final PlannedOutfit? existingPlan;
  final String? initialCatalogOutfitId;
  final String? initialOccasion;
  final String? initialSeason;
  const CreateOutfitPlanScreen({
    super.key,
    this.existingPlan,
    this.initialCatalogOutfitId,
    this.initialOccasion,
    this.initialSeason,
  });

  @override
  State<CreateOutfitPlanScreen> createState() => _CreateOutfitPlanScreenState();
}

class _CreateOutfitPlanScreenState extends State<CreateOutfitPlanScreen> {
  final _storage = LocalStorageService();
  final _notesCtrl = TextEditingController();
  bool _saving = false;
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 8, minute: 0);

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  String _occasion = 'Casual';
  String _season = 'All';
  String _catalogOutfitId = '';
  Set<String> _selectedItemIds = {};
  List<ClothingItem> _wardrobeItems = [];
  bool _loadingWardrobe = true;
  String _weatherTip = '';

  bool get _isEditing => widget.existingPlan != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final p = widget.existingPlan!;
      _selectedDate = p.plannedDate;
      _occasion = p.occasion;
      _season = p.season;
      _catalogOutfitId = p.catalogOutfitId;
      _selectedItemIds = Set.from(p.clothingItemIds);
      _notesCtrl.text = p.notes;
      _reminderEnabled = p.reminderEnabled;
      if (p.reminderTime.contains(':')) {
        final parts = p.reminderTime.split(':');
        _reminderTime = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 8,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    } else {
      if (widget.initialCatalogOutfitId != null) {
        _catalogOutfitId = widget.initialCatalogOutfitId!;
      }
      if (widget.initialOccasion != null &&
          ClothingItem.occasionOptions.contains(widget.initialOccasion)) {
        _occasion = widget.initialOccasion!;
      }
      if (widget.initialSeason != null && widget.initialSeason!.isNotEmpty) {
        _season = widget.initialSeason!;
      }
    }
    _loadWardrobe();
    _updateWeatherTip();
  }

  Future<void> _loadWardrobe() async {
    final items = await _storage.getAllClothingItems();
    if (mounted) {
      setState(() {
        _wardrobeItems = items;
        _loadingWardrobe = false;
      });
    }
  }

  void _updateWeatherTip() {
    // Simple seasonal guidance based on current month (no live forecast)
    final month = _selectedDate.month;
    if (month >= 6 && month <= 9) {
      _weatherTip =
          'Summer: Choose breathable cotton or lawn fabrics. Light colours help stay cool.';
    } else if (month >= 11 || month <= 2) {
      _weatherTip =
          'Winter: Layer up! A shawl, sweater, or jacket will keep you warm.';
    } else if (month == 7 || month == 8) {
      _weatherTip =
          'Monsoon season: Consider dark colours and rubber-soled shoes.';
    } else {
      _weatherTip = 'Mild weather: Any medium-weight fabric works well.';
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppStyle.dustyPink,
            onPrimary: AppStyle.onGold,
            surface: AppStyle.white,
            onSurface: AppStyle.darkBrown,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _updateWeatherTip();
      });
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked != null) {
      setState(() => _reminderTime = picked);
    }
  }

  Future<void> _save() async {
    if (_occasion.isEmpty) {
      _showSnack('Please select an occasion', error: true);
      return;
    }

    setState(() => _saving = true);

    final reminderTimeStr =
        '${_reminderTime.hour.toString().padLeft(2, '0')}:${_reminderTime.minute.toString().padLeft(2, '0')}';

    final plan = PlannedOutfit(
      id: _isEditing ? widget.existingPlan!.id : null,
      plannedDate: _selectedDate,
      occasion: _occasion,
      season: _season,
      clothingItemIds: _selectedItemIds.toList(),
      catalogOutfitId: _catalogOutfitId,
      notes: _notesCtrl.text.trim(),
      reminderEnabled: _reminderEnabled,
      reminderTime: reminderTimeStr,
    );

    if (_isEditing) {
      await _storage.updatePlannedOutfit(plan);
    } else {
      await _storage.insertPlannedOutfit(plan);
    }

    // Schedule notification if enabled
    if (_reminderEnabled) {
      final granted = await NotificationService().requestPermission();
      if (granted) {
        await NotificationService().scheduleOutfitReminder(
          id: NotificationService.notificationIdFromPlanId(plan.id),
          outfitTitle: plan.occasion,
          scheduledDate: plan.plannedDate,
          time: reminderTimeStr,
        );
      }
    } else {
      await NotificationService().cancelReminder(
        NotificationService.notificationIdFromPlanId(plan.id),
      );
    }

    if (mounted) {
      _showSnack(_isEditing ? 'Plan updated!' : 'Outfit plan saved!',
          error: false);
      Navigator.of(context).pop();
    }
  }

  void _showSnack(String msg, {required bool error}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.lato(color: Colors.white)),
        backgroundColor: error ? AppStyle.errorRed : AppStyle.successGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  // Group wardrobe items by category
  Map<String, List<ClothingItem>> get _groupedItems {
    final map = <String, List<ClothingItem>>{};
    for (final item in _wardrobeItems) {
      map.putIfAbsent(item.category, () => []).add(item);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: Text(_isEditing ? 'Edit Outfit Plan' : 'Plan an Outfit'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _isEditing ? 'Update' : 'Save',
              style: GoogleFonts.lato(
                  color: AppStyle.dustyPink,
                  fontWeight: FontWeight.w700,
                  fontSize: 15),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Date selection ───────────────────────────────────────
            Text('Select Date', style: AppStyle.heading3Static),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppStyle.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppStyle.dustyPink, width: 1.5),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today,
                        color: AppStyle.dustyPink, size: 22),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE').format(_selectedDate),
                          style: AppStyle.captionStatic,
                        ),
                        Text(
                          DateFormat('d MMMM yyyy').format(_selectedDate),
                          style: AppStyle.bodyStatic.copyWith(
                              fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const Icon(Icons.edit_outlined,
                        color: AppStyle.mutedGrey, size: 18),
                  ],
                ),
              ),
            ),

            // ─── Weather tip ──────────────────────────────────────────
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppStyle.sageGreen,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.wb_sunny_outlined,
                      color: AppStyle.darkBrown, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _weatherTip,
                      style: AppStyle.captionStatic
                          .copyWith(color: AppStyle.darkBrown),
                    ),
                  ),
                ],
              ),
            ),

            // ─── Occasion ─────────────────────────────────────────────
            const SizedBox(height: 20),
            Text('Occasion', style: AppStyle.heading3Static),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ClothingItem.occasionOptions.map((occ) {
                final selected = _occasion == occ;
                return ChoiceChip(
                  label: Text(occ),
                  selected: selected,
                  onSelected: (_) => setState(() => _occasion = occ),
                  selectedColor: AppStyle.dustyPink,
                  backgroundColor: AppStyle.white,
                  labelStyle: GoogleFonts.lato(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppStyle.darkBrown,
                  ),
                  side: BorderSide(
                      color:
                          selected ? AppStyle.dustyPink : AppStyle.lightBorder),
                );
              }).toList(),
            ),

            // ─── Select from wardrobe ─────────────────────────────────
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Select Clothing Items', style: AppStyle.heading3Static),
                Text(
                  '${_selectedItemIds.length} selected',
                  style: AppStyle.captionStatic.copyWith(
                      color: AppStyle.dustyPink, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Choose items from your wardrobe. You can select one or more.',
              style: AppStyle.captionStatic,
            ),
            const SizedBox(height: 12),

            _loadingWardrobe
                ? const Center(
                    child: CircularProgressIndicator(color: AppStyle.dustyPink))
                : _wardrobeItems.isEmpty
                    ? _emptyWardrobe()
                    : _buildWardrobeSelector(),

            // ─── Notes ───────────────────────────────────────────────
            const SizedBox(height: 20),
            Text('Notes', style: AppStyle.heading3Static),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: AppStyle.inputDecoration(
                label: 'Add notes (optional)',
                hint: 'e.g., For Ayesha\'s wedding — formal, dusty rose theme',
              ),
            ),

            // ─── Reminder ─────────────────────────────────────────────
            const SizedBox(height: 20),
            Text('Outfit Reminder', style: AppStyle.heading3Static),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppStyle.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppStyle.lightBorder),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Reminder'),
                    subtitle:
                        const Text('Get notified on the day of your outfit'),
                    value: _reminderEnabled,
                    activeThumbColor: AppStyle.dustyPink,
                    onChanged: (v) => setState(() => _reminderEnabled = v),
                  ),
                  if (_reminderEnabled) ...[
                    const Divider(color: AppStyle.lightBorder, height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.alarm_outlined,
                          color: AppStyle.dustyPink),
                      title: const Text('Reminder Time'),
                      trailing: Text(
                        _reminderTime.format(context),
                        style: GoogleFonts.lato(
                            fontWeight: FontWeight.w700,
                            color: AppStyle.dustyPink),
                      ),
                      onTap: _pickReminderTime,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 32),

            // ─── Outfit summary preview ───────────────────────────────
            if (_selectedItemIds.isNotEmpty) _buildOutfitPreview(),

            const SizedBox(height: 24),

            // ─── Save button ─────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: AppStyle.primaryButton,
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_isEditing ? 'Update Plan' : 'Save Outfit Plan'),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildWardrobeSelector() {
    return Column(
      children: _groupedItems.entries.map((entry) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(entry.key,
                  style: AppStyle.label(context)
                      .copyWith(fontWeight: FontWeight.w700)),
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.8,
              ),
              itemCount: entry.value.length,
              itemBuilder: (ctx, i) {
                final item = entry.value[i];
                final selected = _selectedItemIds.contains(item.id);
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (selected) {
                        _selectedItemIds.remove(item.id);
                      } else {
                        _selectedItemIds.add(item.id);
                      }
                    });
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? AppStyle.dustyPink
                            : AppStyle.lightBorder,
                        width: selected ? 2 : 1,
                      ),
                      color: selected ? AppStyle.lightPink : AppStyle.white,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (item.imagePath.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: FashionImage(
                              path: item.imagePath,
                              height: 56,
                              width: 56,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Container(
                            height: 56,
                            width: 56,
                            decoration: BoxDecoration(
                              color: AppStyle.lightPink,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.checkroom,
                              color: selected
                                  ? AppStyle.dustyPink
                                  : AppStyle.lightBorder,
                              size: 28,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            item.name,
                            style: AppStyle.captionStatic.copyWith(
                              fontSize: 10,
                              color: selected
                                  ? AppStyle.dustyPink
                                  : AppStyle.darkBrown,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w400,
                            ),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (selected)
                          const Icon(Icons.check_circle,
                              color: AppStyle.dustyPink, size: 14),
                      ],
                    ),
                  ),
                );
              },
            ),
            const Divider(color: AppStyle.lightBorder, height: 24),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildOutfitPreview() {
    final selectedItems =
        _wardrobeItems.where((i) => _selectedItemIds.contains(i.id)).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppStyle.sageGreen,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_outline,
                  color: AppStyle.successGreen, size: 20),
              const SizedBox(width: 8),
              Text(
                _selectedDate.difference(DateTime.now()).inDays <= 1
                    ? "Tomorrow's Outfit is Ready!"
                    : 'Outfit Preview',
                style: AppStyle.bodyStatic.copyWith(
                    fontWeight: FontWeight.w700, color: AppStyle.darkBrown),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${DateFormat('EEEE, d MMM yyyy').format(_selectedDate)}  •  $_occasion',
            style: AppStyle.captionStatic,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                selectedItems.map((item) => _selectedItemChip(item)).toList(),
          ),
        ],
      ),
    );
  }

  Widget _selectedItemChip(ClothingItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.checkroom, size: 14, color: AppStyle.dustyPink),
          const SizedBox(width: 6),
          Text(item.name,
              style: AppStyle.captionStatic.copyWith(
                  fontWeight: FontWeight.w600, color: AppStyle.darkBrown)),
        ],
      ),
    );
  }

  Widget _emptyWardrobe() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.checkroom_outlined,
              size: 44, color: AppStyle.lightBorder),
          const SizedBox(height: 10),
          Text('Your wardrobe is empty',
              style: AppStyle.bodyStatic, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            'Add clothes in My Wardrobe first,\nthen return to plan your outfit.',
            style: AppStyle.captionStatic,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
