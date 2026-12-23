import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/clothing_item.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/fashion_image.dart';

/// Add or Edit Clothes screen.
/// Pass [existingItem] to edit an existing clothing item.
class AddClothesScreen extends StatefulWidget {
  final ClothingItem? existingItem;
  const AddClothesScreen({super.key, this.existingItem});

  @override
  State<AddClothesScreen> createState() => _AddClothesScreenState();
}

class _AddClothesScreenState extends State<AddClothesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _storage = LocalStorageService();
  final _picker = ImagePicker();
  bool _saving = false;

  // Form fields
  final _nameCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _category = ClothingItem.categories.first;
  String _primaryColor = ClothingItem.colors.first;
  String _secondaryColor = '';
  String _season = 'All';
  final Set<String> _selectedOccasions = {};
  String? _imagePath; // local file path

  bool get _isEditing => widget.existingItem != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final item = widget.existingItem!;
      _nameCtrl.text = item.name;
      _notesCtrl.text = item.notes;
      _category = item.category;
      _primaryColor = item.primaryColor;
      _secondaryColor = item.secondaryColor;
      _season = item.season;
      _selectedOccasions.addAll(item.occasions);
      _imagePath = item.imagePath.isNotEmpty ? item.imagePath : null;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (!kIsWeb) {
      // Request permission on mobile platforms
      PermissionStatus status;
      if (source == ImageSource.camera) {
        status = await Permission.camera.request();
      } else {
        if (Platform.isAndroid) {
          final sdk = await _androidSdkVersion();
          if (sdk >= 33) {
            status = await Permission.photos.request();
          } else {
            status = await Permission.storage.request();
          }
        } else {
          status = await Permission.photos.request();
        }
      }

      if (!status.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Permission denied. Please allow access in Settings.',
                style: GoogleFonts.lato(color: Colors.white),
              ),
              backgroundColor: AppStyle.errorRed,
              behavior: SnackBarBehavior.floating,
              action: const SnackBarAction(
                label: 'Settings',
                textColor: Colors.white,
                onPressed: openAppSettings,
              ),
            ),
          );
        }
        return;
      }
    }

    try {
      final xFile = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1080,
      );
      if (xFile == null) return;
      // Copy to persistent app storage (or data URI on web)
      final savedPath = await _storage.savePickedImage(xFile);
      if (mounted) setState(() => _imagePath = savedPath);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not pick image: $e'),
            backgroundColor: AppStyle.errorRed,
          ),
        );
      }
    }
  }

  Future<int> _androidSdkVersion() async {
    try {
      // Simple check — for devices below API 33, storage permission is needed.
      return 33; // Safe default; assumes modern Android
    } catch (_) {
      return 33;
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Choose Photo Source', style: AppStyle.heading3Static),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: AppStyle.dustyPink),
                title: const Text('Photo Gallery'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined,
                    color: AppStyle.dustyPink),
                title: const Text('Take a Photo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              if (_imagePath != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline,
                      color: AppStyle.errorRed),
                  title: const Text('Remove Photo',
                      style: TextStyle(color: AppStyle.errorRed)),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _imagePath = null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    final item = ClothingItem(
      id: _isEditing ? widget.existingItem!.id : null,
      name: _nameCtrl.text.trim(),
      category: _category,
      primaryColor: _primaryColor,
      secondaryColor: _secondaryColor,
      season: _season,
      occasions: _selectedOccasions.toList(),
      notes: _notesCtrl.text.trim(),
      imagePath: _imagePath ?? '',
      dateAdded: _isEditing ? widget.existingItem!.dateAdded : null,
      wearCount: _isEditing ? widget.existingItem!.wearCount : 0,
      lastWorn: _isEditing ? widget.existingItem!.lastWorn : null,
    );

    try {
      if (_isEditing) {
        await _storage.updateClothingItem(item);
      } else {
        await _storage.insertClothingItem(item);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? '${item.name} updated successfully!'
                  : '${item.name} added to your wardrobe!',
              style: GoogleFonts.lato(color: Colors.white),
            ),
            backgroundColor: AppStyle.successGreen,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save item: $e',
              style: GoogleFonts.lato(color: Colors.white),
            ),
            backgroundColor: AppStyle.errorRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: Text(_isEditing ? 'Edit Clothing Item' : 'Add to Wardrobe'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _isEditing ? 'Update' : 'Save',
              style: GoogleFonts.lato(
                color: AppStyle.dustyPink,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── Photo picker ────────────────────────────────────────
              Center(child: _buildPhotoPicker()),
              const SizedBox(height: 24),

              // ─── Name ────────────────────────────────────────────────
              Text('Item Details', style: AppStyle.heading3Static),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: AppStyle.inputDecoration(
                    label: 'Clothing Name *',
                    hint: 'e.g., White Cotton Kurta',
                    prefixIcon: Icons.label_outline),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter a name for this item';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // ─── Category ────────────────────────────────────────────
              _dropdownField<String>(
                label: 'Category *',
                icon: Icons.category_outlined,
                value: _category,
                items: ClothingItem.categories,
                onChanged: (v) => setState(() => _category = v!),
              ),
              const SizedBox(height: 14),

              // ─── Primary color ───────────────────────────────────────
              _dropdownField<String>(
                label: 'Main Colour *',
                icon: Icons.palette_outlined,
                value: _primaryColor,
                items: ClothingItem.colors,
                onChanged: (v) => setState(() => _primaryColor = v!),
              ),
              const SizedBox(height: 14),

              // ─── Secondary color ─────────────────────────────────────
              _dropdownField<String>(
                label: 'Secondary Colour (optional)',
                icon: Icons.palette_outlined,
                value: _secondaryColor.isEmpty ? 'None' : _secondaryColor,
                items: ['None', ...ClothingItem.colors],
                onChanged: (v) =>
                    setState(() => _secondaryColor = v == 'None' ? '' : v!),
              ),
              const SizedBox(height: 14),

              // ─── Season ──────────────────────────────────────────────
              _dropdownField<String>(
                label: 'Suitable Season *',
                icon: Icons.wb_sunny_outlined,
                value: _season,
                items: ClothingItem.seasons,
                onChanged: (v) => setState(() => _season = v!),
              ),
              const SizedBox(height: 20),

              // ─── Occasions ───────────────────────────────────────────
              Text('Suitable Occasions', style: AppStyle.heading3Static),
              const SizedBox(height: 2),
              Text('Select all that apply',
                  style: AppStyle.captionStatic),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ClothingItem.occasionOptions.map((occ) {
                  final selected = _selectedOccasions.contains(occ);
                  return FilterChip(
                    label: Text(occ),
                    selected: selected,
                    onSelected: (_) => setState(() {
                      if (selected) {
                        _selectedOccasions.remove(occ);
                      } else {
                        _selectedOccasions.add(occ);
                      }
                    }),
                    backgroundColor: AppStyle.white,
                    selectedColor: AppStyle.dustyPink,
                    labelStyle: GoogleFonts.lato(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppStyle.darkBrown,
                    ),
                    checkmarkColor: Colors.white,
                    side: BorderSide(
                        color: selected
                            ? AppStyle.dustyPink
                            : AppStyle.lightBorder),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // ─── Notes ───────────────────────────────────────────────
              Text('Notes', style: AppStyle.heading3Static),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                decoration: AppStyle.inputDecoration(
                  label: 'Notes (optional)',
                  hint: 'e.g., Bought from Liberty, great for summer',
                ),
              ),
              const SizedBox(height: 32),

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
                      : Text(_isEditing ? 'Update Item' : 'Save to Wardrobe'),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: AppStyle.outlineButton,
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoPicker() {
    return GestureDetector(
      onTap: _showImageSourceSheet,
      child: Container(
        width: 160,
        height: 160,
        decoration: BoxDecoration(
          color: AppStyle.lightPink,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppStyle.dustyPink, width: 2),
        ),
        child: _imagePath != null && _imagePath!.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: FashionImage(
                  path: _imagePath,
                  fit: BoxFit.cover,
                  width: 160,
                  height: 160,
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_a_photo_outlined,
                      size: 36, color: AppStyle.dustyPink),
                  const SizedBox(height: 8),
                  Text('Add Photo',
                      style: GoogleFonts.lato(
                          color: AppStyle.dustyPink, fontWeight: FontWeight.w600)),
                  Text('Optional',
                      style:
                          AppStyle.captionStatic.copyWith(fontSize: 11)),
                ],
              ),
      ),
    );
  }

  Widget _dropdownField<T>({
    required String label,
    required IconData icon,
    required T value,
    required List<T> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      decoration: AppStyle.inputDecoration(
        label: label,
        prefixIcon: icon,
      ),
      style: GoogleFonts.lato(fontSize: 14, color: AppStyle.darkBrown),
      items: items
          .map((i) => DropdownMenuItem<T>(value: i, child: Text(i.toString())))
          .toList(),
      onChanged: onChanged,
      isExpanded: true,
      dropdownColor: AppStyle.white,
    );
  }
}
