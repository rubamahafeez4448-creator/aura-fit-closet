import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/user_account.dart';
import '../services/auth_service.dart';
import '../services/local_storage_service.dart';
import '../style/app_style.dart';
import '../widgets/fashion_image.dart';
import 'edit_profile_screen.dart';
import 'change_password_screen.dart';
import 'favorites_screen.dart';
import 'login_history_screen.dart';
import 'outfit_history_screen.dart';
import 'wardrobe_screen.dart';
import 'welcome_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserProfile? _profile;
  int _wardrobeCount = 0;
  int _favCount = 0;
  int _historyCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceSync = false}) async {
    final storage = LocalStorageService();
    try {
      await storage.syncWithCloud(force: forceSync);
    } catch (_) {}
    final profile = await storage.getProfile();
    final clothes = await storage.getAllClothingItems();
    final favs = await storage.getFavoriteOutfitIds();
    final history = await storage.getWearHistory();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _wardrobeCount = clothes.length;
      _favCount = favs.length;
      _historyCount = history.length;
    });
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppStyle.warmCream,
        title: const Text('Profile'),
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(forceSync: true),
        color: AppStyle.dustyPink,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            Center(
              child: CircleAvatar(
                radius: 48,
                backgroundColor: AppStyle.lightPink,
                backgroundImage:
                    p != null && p.photoPath.isNotEmpty ? null : null,
                child: p != null && p.photoPath.isNotEmpty
                    ? ClipOval(
                        child: FashionImage(
                          path: p.photoPath,
                          width: 96,
                          height: 96,
                        ),
                      )
                    : Text(
                        (p?.fullName.isNotEmpty == true)
                            ? p!.fullName[0].toUpperCase()
                            : 'A',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 36,
                          color: AppStyle.dustyPink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              p?.fullName.isNotEmpty == true ? p!.fullName : 'Your Profile',
              style: AppStyle.heading2Static,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              p?.email ?? '',
              style: AppStyle.captionStatic,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            _infoChipRow(p),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: AppStyle.primaryButton,
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const EditProfileScreen()),
                  );
                  _load();
                },
                child: const Text('Edit Profile'),
              ),
            ),
            const SizedBox(height: 24),
            _navTile(Icons.checkroom_outlined, 'My Wardrobe',
                '$_wardrobeCount personal items', () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WardrobeScreen()),
              );
            }),
            _navTile(Icons.favorite_outline, 'My Favorites',
                '$_favCount saved outfits', () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FavoritesScreen()),
              );
            }),
            _navTile(
                Icons.history, 'My Outfit History', '$_historyCount worn looks',
                () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const OutfitHistoryScreen()),
              );
            }),
            _navTile(
              Icons.lock_reset_outlined,
              'Change Password',
              'Verify your current password and set a new one',
              () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ChangePasswordScreen(),
                ),
              ),
            ),
            _navTile(
              Icons.login,
              'Login History',
              'View recent account sign-ins',
              () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LoginHistoryScreen(),
                ),
              ),
            ),
            _navTile(Icons.settings_outlined, 'Settings',
                'City and temperature unit', () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              );
            }),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: AppStyle.outlineButton,
                onPressed: _logout,
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Logout'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChipRow(UserProfile? p) {
    if (p == null) return const SizedBox.shrink();
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        if (p.city.isNotEmpty) _chip(Icons.location_city_outlined, p.city),
        _chip(Icons.style_outlined, p.preferredStyle),
        if (p.favoriteColors.isNotEmpty)
          _chip(Icons.palette_outlined, p.favoriteColors.take(3).join(', ')),
      ],
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppStyle.lightBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppStyle.dustyPink),
          const SizedBox(width: 6),
          Text(label,
              style: AppStyle.captionStatic.copyWith(
                  fontWeight: FontWeight.w600, color: AppStyle.darkBrown)),
        ],
      ),
    );
  }

  Widget _navTile(
      IconData icon, String title, String subtitle, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppStyle.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppStyle.lightShadow,
      ),
      child: ListTile(
        leading: Icon(icon, color: AppStyle.dustyPink),
        title: Text(title,
            style: AppStyle.bodyStatic.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: AppStyle.captionStatic),
        trailing: const Icon(Icons.chevron_right, color: AppStyle.mutedGrey),
        onTap: onTap,
      ),
    );
  }
}
