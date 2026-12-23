import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../data/outfit_data.dart';
import '../models/clothing_item.dart';
import '../models/planned_outfit.dart';
import '../models/user_account.dart';
import 'database_helper.dart';
import 'supabase_service.dart';
import 'sync_service.dart';

/// Offline-first persistence for Aura Fit Closet backed by SQLite
/// (`aura_fit_closet.db`) and synchronized with Supabase PostgreSQL & Storage.
/// Keeps all user data scoped by active user ID across restarts on mobile,
/// desktop, and web.
class LocalStorageService {
  static final LocalStorageService _instance = LocalStorageService._internal();
  factory LocalStorageService() => _instance;
  LocalStorageService._internal();

  static const _sessionUserIdKey = 'session_user_id';
  static const _loggedInKey = 'isLoggedIn';
  static const _currentLocationWeatherKey = 'use_current_location_weather';

  final DatabaseHelper _db = DatabaseHelper();
  final SyncService _sync = SyncService();

  Future<SharedPreferences> get _prefs async => SharedPreferences.getInstance();

  Future<String?> _uid() async {
    final remoteUserId = SupabaseService.client?.auth.currentUser?.id;
    if (remoteUserId != null) return remoteUserId;
    final prefs = await _prefs;
    if (prefs.containsKey(_loggedInKey) &&
        prefs.getBool(_loggedInKey) == false) {
      return null;
    }
    final uid = prefs.getString(_sessionUserIdKey);
    if (uid == null || uid.isEmpty) return null;
    return uid;
  }

  /// Runs bidirectional sync with Supabase when online & authenticated.
  Future<SyncResult> syncWithCloud({bool force = false}) {
    return force ? _sync.syncAll() : _sync.syncIfDue();
  }

  /// Initializes profile and preferences, pulling remote state first if needed.
  Future<void> ensureUserDefaults(UserAccount account) async {
    if (SupabaseService.client?.auth.currentUser != null) {
      await _sync.syncAll(userId: account.id);
    }

    final existingPrefs = await _db.getPreferences(account.id);
    final oldFavoritesSeeded =
        ((existingPrefs?['demo_fav_seeded'] as num?)?.toInt() ?? 0) == 1;
    final storedCity = (existingPrefs?['city'] as String?)?.trim() ?? '';
    final city =
        oldFavoritesSeeded && storedCity == 'Karachi' ? '' : storedCity;

    if (oldFavoritesSeeded) {
      const oldDemoIds = [
        'outfit_002',
        'outfit_007',
        'outfit_016',
        'outfit_022'
      ];
      for (final outfitId in oldDemoIds) {
        await _db.removeFavoriteOutfit(account.id, outfitId);
      }
    }
    if (existingPrefs == null || oldFavoritesSeeded) {
      await _db.upsertPreferences(
        userId: account.id,
        city: city,
        temperatureUnit:
            (existingPrefs?['temperature_unit'] as String?) ?? 'C',
        demoFavSeeded: false,
      );
    }

    final existingProfile = await _db.getProfile(account.id);
    if (existingProfile == null) {
      await saveProfile(UserProfile(
        userId: account.id,
        fullName: account.fullName,
        email: account.email,
        city: city,
        preferredStyle: 'Eastern',
        favoriteColors: const ['Dusty Pink', 'White', 'Navy Blue'],
      ));
    } else if (oldFavoritesSeeded && existingProfile.city == 'Karachi') {
      await saveProfile(existingProfile.copyWith(city: city));
    }
  }

  Future<UserProfile?> getProfile() async {
    final uid = await _uid();
    if (uid == null) return null;

    var local = await _db.getProfile(uid);
    if (local == null && SupabaseService.client?.auth.currentUser != null) {
      await _sync.syncAll(userId: uid);
      local = await _db.getProfile(uid);
    }
    return local;
  }

  Future<void> saveProfile(UserProfile profile) async {
    final updated = profile.copyWith(updatedAt: DateTime.now().toUtc());
    await _db.upsertProfile(updated);

    final prefs = await _prefs;
    await prefs.setString('userName', updated.fullName);
    await prefs.setString('userEmail', updated.email);

    final client = SupabaseService.client;
    if (client?.auth.currentUser != null) {
      try {
        await client!.auth.updateUser(
          UserAttributes(data: {'full_name': updated.fullName}),
        );
      } catch (_) {}
      await _sync.syncAll(userId: updated.userId);
    }
  }

  Future<String> getTempUnit() async {
    final uid = await _uid();
    if (uid == null) return 'C';
    var prefsRow = await _db.getPreferences(uid);
    if (prefsRow == null && SupabaseService.client?.auth.currentUser != null) {
      await _sync.syncAll(userId: uid);
      prefsRow = await _db.getPreferences(uid);
    }
    final unit = prefsRow?['temperature_unit'] as String?;
    return (unit != null && unit.isNotEmpty) ? unit : 'C';
  }

  Future<void> setTempUnit(String unit) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.upsertPreferences(userId: uid, temperatureUnit: unit);
    await _sync.syncAll(userId: uid);
  }

  Future<String> getCity() async {
    final uid = await _uid();
    if (uid == null) return '';
    var prefsRow = await _db.getPreferences(uid);
    if (prefsRow == null && SupabaseService.client?.auth.currentUser != null) {
      await _sync.syncAll(userId: uid);
      prefsRow = await _db.getPreferences(uid);
    }
    final city = prefsRow?['city'] as String?;
    if (city != null && city.isNotEmpty) return city;
    final profile = await getProfile();
    return profile?.city ?? '';
  }

  Future<void> setCity(String city) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.upsertPreferences(userId: uid, city: city);

    final profile = await getProfile();
    if (profile != null && profile.city != city) {
      await saveProfile(profile.copyWith(city: city));
    } else {
      await _sync.syncAll(userId: uid);
    }
  }

  Future<bool> getUseCurrentLocationWeather() async {
    final uid = await _uid();
    if (uid == null) return false;
    final prefsRow = await _db.getPreferences(uid);
    if (prefsRow != null &&
        prefsRow.containsKey('use_current_location_weather')) {
      return ((prefsRow['use_current_location_weather'] as num?)?.toInt() ??
              0) ==
          1;
    }
    final prefs = await _prefs;
    return prefs.getBool('${_currentLocationWeatherKey}_$uid') ?? false;
  }

  Future<void> setUseCurrentLocationWeather(bool enabled) async {
    final uid = await _uid();
    if (uid == null) return;
    final prefs = await _prefs;
    await prefs.setBool('${_currentLocationWeatherKey}_$uid', enabled);
    await _db.upsertPreferences(
      userId: uid,
      useCurrentLocationWeather: enabled,
    );
    await _sync.syncAll(userId: uid);
  }

  // ─── PERSONAL CLOTHING ITEMS ────────────────────────────────────────────────

  Future<void> insertClothingItem(ClothingItem item) async {
    final uid = await _uid();
    if (uid == null) return;
    final now = DateTime.now().toUtc();
    final personalItem = ClothingItem(
      id: item.id,
      name: item.name,
      category: item.category,
      subcategory: item.subcategory,
      primaryColor: item.primaryColor,
      secondaryColor: item.secondaryColor,
      season: item.season,
      occasions: item.occasions,
      notes: item.notes,
      imagePath: item.imagePath,
      imageUrl: item.imageUrl,
      dateAdded: item.dateAdded,
      updatedAt: now,
      syncStatus: 'pending',
      isDemo: false,
      wearCount: item.wearCount,
      lastWorn: item.lastWorn,
    );
    await _db.insertClothingItem(uid, personalItem);
    await _sync.syncAll(userId: uid);
  }

  Future<List<ClothingItem>> getAllClothingItems() async {
    final uid = await _uid();
    if (uid == null) return [];
    return _db.getClothingItemsByUser(uid);
  }

  Future<ClothingItem?> getClothingItem(String id) async {
    final uid = await _uid();
    if (uid == null) return null;
    return _db.getClothingItemById(uid, id);
  }

  Future<void> updateClothingItem(ClothingItem item) async {
    final uid = await _uid();
    if (uid == null) return;
    final personalItem = ClothingItem(
      id: item.id,
      name: item.name,
      category: item.category,
      subcategory: item.subcategory,
      primaryColor: item.primaryColor,
      secondaryColor: item.secondaryColor,
      season: item.season,
      occasions: item.occasions,
      notes: item.notes,
      imagePath: item.imagePath,
      imageUrl: item.imageUrl,
      dateAdded: item.dateAdded,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: 'pending',
      isDemo: false,
      wearCount: item.wearCount,
      lastWorn: item.lastWorn,
    );
    await _db.updateClothingItem(uid, personalItem);
    await _sync.syncAll(userId: uid);
  }

  Future<void> deleteClothingItem(String id) async {
    final uid = await _uid();
    if (uid == null) return;
    final item = await _db.getClothingItemById(uid, id);
    if (item != null &&
        item.imagePath.isNotEmpty &&
        !item.imagePath.startsWith('assets/') &&
        !item.imagePath.startsWith('data:') &&
        !item.imagePath.startsWith('storage://') &&
        !item.imagePath.startsWith('http') &&
        !kIsWeb) {
      try {
        final file = File(item.imagePath);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    await _db.deleteClothingItem(uid, id);
    await _sync.syncAll(userId: uid);
  }

  Future<List<ClothingItem>> searchClothingItems(String query) async {
    final uid = await _uid();
    if (uid == null) return [];
    if (query.trim().isEmpty) return getAllClothingItems();

    return _db.searchClothingItems(uid, query);
  }

  Future<List<ClothingItem>> filterClothingItems({
    String? category,
    String? color,
    String? season,
    String? occasion,
  }) async {
    final uid = await _uid();
    if (uid == null) return [];

    return _db.filterClothingItems(
      uid,
      category: category,
      color: color,
      season: season,
      occasion: occasion,
    );
  }

  // ─── PLANNED OUTFITS ─────────────────────────────────────────────────────

  Future<void> insertPlannedOutfit(PlannedOutfit plan) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.insertPlannedOutfit(
      uid,
      plan.copyWith(updatedAt: DateTime.now().toUtc()),
    );
    await _sync.syncAll(userId: uid);
  }

  Future<List<PlannedOutfit>> getAllPlannedOutfits() async {
    final uid = await _uid();
    if (uid == null) return [];
    return _db.getPlannedOutfitsByUser(uid);
  }

  Future<PlannedOutfit?> getPlannedOutfitById(String id) async {
    final uid = await _uid();
    if (uid == null) return null;
    return _db.getPlannedOutfitById(uid, id);
  }

  Future<void> updatePlannedOutfit(PlannedOutfit plan) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.updatePlannedOutfit(
      uid,
      plan.copyWith(updatedAt: DateTime.now().toUtc()),
    );
    await _sync.syncAll(userId: uid);
  }

  Future<void> deletePlannedOutfit(String id) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.deletePlannedOutfit(uid, id);
    await _sync.syncAll(userId: uid);
  }

  // ─── FAVORITE SAMPLE OUTFIT IDS ──────────────────────────────────────────

  Future<void> addFavoriteOutfitId(String outfitId,
      {bool isDemo = false}) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.addFavoriteOutfit(uid, outfitId, isDemo: isDemo);
    await _sync.syncAll(userId: uid);
  }

  Future<void> removeFavoriteOutfitId(String outfitId) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.removeFavoriteOutfit(uid, outfitId);
    await _sync.syncAll(userId: uid);
  }

  Future<List<String>> getFavoriteOutfitIds() async {
    final uid = await _uid();
    if (uid == null) return [];
    final rows = await _db.getFavoriteOutfits(uid);
    return rows.map((r) => r['outfit_id'] as String).toList();
  }

  Future<Set<String>> getDemoFavoriteIds() async {
    final uid = await _uid();
    if (uid == null) return {};
    final rows = await _db.getFavoriteOutfits(uid);
    return rows
        .where((r) => ((r['is_demo'] as num?)?.toInt() ?? 0) == 1)
        .map((r) => r['outfit_id'] as String)
        .toSet();
  }

  Future<bool> isOutfitFavorite(String outfitId) async {
    final uid = await _uid();
    if (uid == null) return false;
    return _db.isOutfitFavorite(uid, outfitId);
  }

  // ─── WARDROBE COMBINATIONS ───────────────────────────────────────────────

  Future<void> saveWardrobeFavorite({
    required String id,
    required String name,
    required List<String> clothingItemIds,
    String occasion = '',
    String season = 'All',
    String notes = '',
    List<String> imagePaths = const [],
  }) async {
    final uid = await _uid();
    if (uid == null) return;
    final combo = SavedCombo(
      id: id,
      userId: uid,
      name: name,
      occasion: occasion,
      season: season,
      clothingItemIds: clothingItemIds,
      imagePaths: imagePaths,
      notes: notes,
      isFavorite: true,
    );
    await _db.upsertWardrobeFavorite(combo);
    await _sync.syncAll(userId: uid);
  }

  Future<List<Map<String, dynamic>>> getWardrobeFavorites({
    bool archived = false,
  }) async {
    final uid = await _uid();
    if (uid == null) return [];
    final combos = await _db.getWardrobeFavorites(
      uid,
      isFavorite: !archived,
    );
    return combos
        .map((c) => {
              'id': c.id,
              'userId': c.userId,
              'name': c.name,
              'occasion': c.occasion,
              'season': c.season,
              'clothingItemIds': c.clothingItemIds.join(','),
              'imagePaths': c.imagePaths,
              'notes': c.notes,
              'isFavorite': c.isFavorite,
              'createdAt': c.createdAt.toIso8601String(),
            })
        .toList();
  }

  Future<void> deleteWardrobeFavorite(String id) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.deleteWardrobeFavorite(uid, id);
    await _sync.syncAll(userId: uid);
  }

  Future<void> setWardrobeFavoriteArchived(
    String id, {
    required bool archived,
  }) async {
    final uid = await _uid();
    if (uid == null) return;
    await _db.setWardrobeFavoriteArchived(uid, id, archived: archived);
    await _sync.syncAll(userId: uid);
  }

  // ─── WEAR HISTORY ────────────────────────────────────────────────────────

  Future<void> markWorn({
    required String title,
    String imagePath = '',
    String source = 'catalog',
    String sourceId = '',
  }) async {
    final uid = await _uid();
    if (uid == null) return;
    final record = WearRecord(
      id: const Uuid().v4(),
      userId: uid,
      title: title,
      imagePath: imagePath,
      source: source,
      sourceId: sourceId,
    );
    await _db.insertWearRecord(record);
    await _sync.syncAll(userId: uid);
  }

  Future<List<WearRecord>> getWearHistory() async {
    final uid = await _uid();
    if (uid == null) return [];
    return _db.getWearHistory(uid);
  }

  Future<int> wearCountFor(String sourceId) async {
    final uid = await _uid();
    if (uid == null) return 0;
    return _db.wearCountFor(uid, sourceId);
  }

  Future<DateTime?> lastWornFor(String sourceId) async {
    final uid = await _uid();
    if (uid == null) return null;
    return _db.lastWornFor(uid, sourceId);
  }

  // ─── IMAGE STORAGE ───────────────────────────────────────────────────────

  /// Persists a picked [XFile] across app restarts on both Mobile/Desktop
  /// (saved into app documents `wardrobe_images/`) and Web (encoded as a
  /// persistent data URI stored in SQLite/IndexedDB instead of temporary blob URLs).
  Future<String> savePickedImage(XFile file) async {
    if (kIsWeb) {
      final bytes = await file.readAsBytes();
      final ext = p.extension(file.name).toLowerCase();
      final mime = switch (ext) {
        '.png' => 'image/png',
        '.webp' => 'image/webp',
        '.gif' => 'image/gif',
        _ => 'image/jpeg',
      };
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
    return copyImageToAppStorage(file.path);
  }

  Future<String> copyImageToAppStorage(String sourcePath) async {
    if (sourcePath.isEmpty ||
        sourcePath.startsWith('assets/') ||
        sourcePath.startsWith('data:') ||
        sourcePath.startsWith('storage://') ||
        sourcePath.startsWith('http')) {
      return sourcePath;
    }
    if (kIsWeb) return sourcePath;
    final appDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory(p.join(appDir.path, 'wardrobe_images'));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    if (p.isWithin(imagesDir.path, sourcePath)) {
      return sourcePath;
    }
    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_${p.basename(sourcePath)}';
    final destPath = p.join(imagesDir.path, fileName);
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  String catalogImageForOutfit(String outfitId) {
    final outfit = OutfitData.getById(outfitId);
    if (outfit != null && outfit.resolvedImage.isNotEmpty) {
      return outfit.resolvedImage;
    }
    return 'assets/images/$outfitId.jpg';
  }
}
