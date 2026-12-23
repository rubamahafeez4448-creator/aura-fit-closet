import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../models/clothing_item.dart';
import '../models/user_account.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../utils/input_validators.dart';
import '../widgets/fashion_image.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _storage = LocalStorageService();
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  String _style = 'Eastern';
  final Set<String> _colors = {};
  String _photoPath = '';
  String _tempUnit = 'C';
  bool _loading = true;
  UserProfile? _profile;

  static const cities = [
    'Lahore',
    'Islamabad',
    'Rawalpindi',
    'Faisalabad',
    'Sahiwal',
    'Peshawar',
    'Quetta',
    'Multan',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await _storage.getProfile();
    final unit = await _storage.getTempUnit();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _nameCtrl.text = profile?.fullName ?? '';
      _cityCtrl.text = profile?.city ?? '';
      _style = profile?.preferredStyle ?? 'Eastern';
      _colors.addAll(profile?.favoriteColors ?? []);
      _photoPath = profile?.photoPath ?? '';
      _tempUnit = unit;
      _loading = false;
    });
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null) return;
    final saved = await _storage.savePickedImage(file);
    setState(() => _photoPath = saved);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final current = _profile;
    if (current == null) return;
    setState(() => _loading = true);
    try {
      await _storage.saveProfile(current.copyWith(
        fullName: _nameCtrl.text.trim().isEmpty
            ? current.fullName
            : _nameCtrl.text.trim(),
        city: _cityCtrl.text.trim(),
        preferredStyle: _style,
        favoriteColors: _colors.toList(),
        photoPath: _photoPath,
      ));
      await _storage.setTempUnit(_tempUnit);
      await _storage.setCity(_cityCtrl.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Profile saved',
              style: GoogleFonts.lato(color: Colors.white)),
          backgroundColor: AppStyle.successGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save profile: $error',
              style: GoogleFonts.lato(color: Colors.white)),
          backgroundColor: AppStyle.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        backgroundColor: AppStyle.warmCream,
        title: const Text('Edit Profile'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppStyle.dustyPink))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: GestureDetector(
                      onTap: _pickPhoto,
                      child: CircleAvatar(
                        radius: 44,
                        backgroundColor: AppStyle.lightPink,
                        child: _photoPath.isNotEmpty
                            ? ClipOval(
                                child: FashionImage(
                                  path: _photoPath,
                                  width: 88,
                                  height: 88,
                                ),
                              )
                            : const Icon(Icons.camera_alt_outlined,
                                color: AppStyle.dustyPink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Tap to change photo',
                      textAlign: TextAlign.center,
                      style: AppStyle.captionStatic),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _nameCtrl,
                    validator: InputValidators.name,
                    decoration: AppStyle.inputDecoration(
                      label: 'Full Name',
                      prefixIcon: Icons.person_outline,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Registered email', style: AppStyle.captionStatic),
                  const SizedBox(height: 6),
                  Text(_profile?.email ?? '',
                      style: AppStyle.bodyBold(context)),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _cityCtrl,
                    textCapitalization: TextCapitalization.words,
                    validator: (value) {
                      final city = value?.trim() ?? '';
                      if (city.isEmpty) return null;
                      if (city.length > 100 ||
                          !RegExp(r"^[A-Za-z][A-Za-z .,'-]*$").hasMatch(city)) {
                        return 'Enter a valid city name.';
                      }
                      return null;
                    },
                    decoration: AppStyle.inputDecoration(
                      label: 'City',
                      hint: 'Enter your city (e.g. Sahiwal)',
                      prefixIcon: Icons.location_city_outlined,
                    ).copyWith(
                      helperText: 'Type any city or choose a suggestion.',
                      suffixIcon: PopupMenuButton<String>(
                        tooltip: 'Choose a city',
                        icon: const Icon(Icons.arrow_drop_down),
                        onSelected: (city) =>
                            setState(() => _cityCtrl.text = city),
                        itemBuilder: (context) => cities
                            .map((city) => PopupMenuItem(
                                  value: city,
                                  child: Text(city),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Preferred fashion style',
                      style: AppStyle.heading3Static),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Eastern', 'Western', 'Fusion'].map((s) {
                      final selected = _style == s;
                      return ChoiceChip(
                        label: Text(s),
                        selected: selected,
                        selectedColor: AppStyle.dustyPink,
                        onSelected: (_) => setState(() => _style = s),
                        labelStyle: GoogleFonts.lato(
                          color: selected ? Colors.white : AppStyle.darkBrown,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text('Favorite colours', style: AppStyle.heading3Static),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ClothingItem.colors.take(16).map((c) {
                      final selected = _colors.contains(c);
                      return FilterChip(
                        label: Text(c),
                        selected: selected,
                        selectedColor: AppStyle.dustyPink,
                        onSelected: (_) => setState(() {
                          if (selected) {
                            _colors.remove(c);
                          } else {
                            _colors.add(c);
                          }
                        }),
                        labelStyle: GoogleFonts.lato(
                          fontSize: 12,
                          color: selected ? Colors.white : AppStyle.darkBrown,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text('Temperature unit', style: AppStyle.heading3Static),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'C', label: Text('Celsius (°C)')),
                      ButtonSegment(value: 'F', label: Text('Fahrenheit (°F)')),
                    ],
                    selected: {_tempUnit},
                    onSelectionChanged: (s) =>
                        setState(() => _tempUnit = s.first),
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    style: AppStyle.primaryButton,
                    onPressed: _save,
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
    );
  }
}
