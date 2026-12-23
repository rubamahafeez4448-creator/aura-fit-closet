import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_aura/models/clothing_item.dart';
import 'package:flutter_aura/models/outfit.dart';
import 'package:flutter_aura/models/planned_outfit.dart';
import 'package:flutter_aura/models/user_account.dart';
import 'package:flutter_aura/screens/mix_match_screen.dart';
import 'package:flutter_aura/services/auth_service.dart';
import 'package:flutter_aura/services/database_helper.dart';
import 'package:flutter_aura/services/local_storage_service.dart';
import 'package:flutter_aura/services/supabase_service.dart';
import 'package:flutter_aura/services/sync_service.dart';
import 'package:flutter_aura/services/wardrobe_recommendation_service.dart';

class InMemoryRemoteGateway implements SyncRemoteGateway {
  @override
  String? authenticatedUserId;

  bool offline = false;
  final Map<String, List<Map<String, dynamic>>> tables = {
    'profiles': [],
    'user_preferences': [],
    'clothing_items': [],
    'favorites': [],
    'saved_outfits': [],
    'planned_outfits': [],
    'outfit_items': [],
    'wear_history': [],
  };
  final List<String> uploadedImages = [];
  final List<String> deletedImages = [];

  @override
  Future<void> upsertRow(
    String table,
    Map<String, dynamic> data, {
    String? onConflict,
  }) async {
    if (offline) throw Exception('Network unavailable');
    final list = tables.putIfAbsent(table, () => []);
    final row = Map<String, dynamic>.from(data);
    final idx = list.indexWhere((existing) {
      if (onConflict == 'user_id') {
        return existing['user_id'] == row['user_id'];
      }
      if (onConflict == 'user_id,outfit_id') {
        return existing['user_id'] == row['user_id'] &&
            existing['outfit_id'] == row['outfit_id'];
      }
      return existing['id'] == row['id'];
    });
    if (idx == -1) {
      list.add(row);
    } else {
      list[idx] = {...list[idx], ...row};
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchRows(
    String table,
    String userId,
  ) async {
    if (offline) throw Exception('Network unavailable');
    final list = tables[table] ?? const [];
    return list
        .where((r) => r['user_id'] == userId)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<void> replaceOutfitItems({
    required String userId,
    required String outfitId,
    required String outfitType,
    required List<String> clothingItemIds,
  }) async {
    if (offline) throw Exception('Network unavailable');
    final col =
        outfitType == 'planned' ? 'planned_outfit_id' : 'saved_outfit_id';
    final list = tables.putIfAbsent('outfit_items', () => []);
    list.removeWhere(
        (r) => r['user_id'] == userId && r[col] == outfitId);
    for (final itemId in clothingItemIds) {
      list.add({
        'user_id': userId,
        col: outfitId,
        'clothing_item_id': itemId,
      });
    }
  }

  @override
  Future<String?> uploadClothingImage({
    required String userId,
    required String itemId,
    required String localPath,
  }) async {
    if (offline) throw Exception('Network unavailable');
    final ref = 'storage://wardrobe-images/$userId/clothing/$itemId.jpg';
    uploadedImages.add(ref);
    return ref;
  }

  @override
  Future<String?> uploadProfilePhoto({
    required String userId,
    required String localPath,
  }) async {
    if (offline) throw Exception('Network unavailable');
    final ref = 'storage://wardrobe-images/$userId/profile/avatar.jpg';
    uploadedImages.add(ref);
    return ref;
  }

  @override
  Future<void> deleteRemoteImage(String path) async {
    if (offline) throw Exception('Network unavailable');
    deletedImages.add(path);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  late Directory tempDir;
  late InMemoryRemoteGateway gateway;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('aura_fit_sync_test_');
    final dbPath = p.join(tempDir.path, DatabaseHelper.databaseName);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );

    SharedPreferences.setMockInitialValues({});
    SupabaseService.disabledForTesting = true;
    AuthService.localAuthenticationEnabledForTests = true;
    gateway = InMemoryRemoteGateway();
    SyncService().setGatewayForTesting(gateway);
    await DatabaseHelper().closeForTesting();
    DatabaseHelper.setDatabasePathForTesting(dbPath);
    await DatabaseHelper.initializeDatabaseFactory();
    await DatabaseHelper().database;
  });

  tearDown(() async {
    SyncService().setGatewayForTesting(null);
    AuthService.localAuthenticationEnabledForTests = false;
    SupabaseService.disabledForTesting = false;
    await DatabaseHelper().closeForTesting();
    DatabaseHelper.setDatabasePathForTesting(null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Category IDs map deterministically for clothing and catalog outfits',
      () {
    final shirt = ClothingItem(
      name: 'Cotton Shirt',
      category: 'Shirts & Tops',
      primaryColor: 'White',
    );
    expect(shirt.categoryId, 'cat_shirts_tops');
    expect(ClothingItem.categoryIdFor('Shoes & Sandals'), 'cat_shoes_sandals');
    expect(ClothingItem.categoryNameForId('cat_jeans'), 'Jeans');
    expect(ClothingItem.slotForCategory('cat_kurtas_kameez'), 'top');
    expect(Outfit.categoryIdFor('Office / Formal'), 'outfit_cat_office_formal');
  });

  test(
      'Offline edits queue in SQLite and synchronize on reconnect without duplicates',
      () async {
    final auth = AuthService();
    final storage = LocalStorageService();

    final signup = await auth.signUp(
      fullName: 'Offline Sync User',
      email: 'offline@example.com',
      password: 'Password123!',
    );
    expect(signup.success, isTrue);
    final uid = signup.user!.id;
    gateway.authenticatedUserId = uid;

    // Go offline before adding item, favorite, planned outfit, and wear record.
    gateway.offline = true;
    final imgFile = File(p.join(tempDir.path, 'kurta.jpg'));
    await imgFile.writeAsBytes([10, 20, 30]);

    const itemId = '00000000-0000-4000-8000-000000000101';
    const comboId = '00000000-0000-4000-8000-000000000201';
    const planId = '00000000-0000-4000-8000-000000000301';

    await storage.insertClothingItem(ClothingItem(
      id: itemId,
      name: 'Ivory Kurta',
      category: 'Kurtas & Kameez',
      primaryColor: 'Cream',
      season: 'Summer',
      occasions: const ['Casual'],
      imagePath: imgFile.path,
    ));
    await storage.addFavoriteOutfitId('outfit_003');
    await storage.saveWardrobeFavorite(
      id: comboId,
      name: 'Ivory Combo',
      occasion: 'Casual',
      season: 'Summer',
      clothingItemIds: const [itemId],
    );
    await storage.insertPlannedOutfit(PlannedOutfit(
      id: planId,
      plannedDate: DateTime(2026, 12, 25),
      occasion: 'Casual',
      season: 'Summer',
      clothingItemIds: const [itemId],
    ));
    await storage.markWorn(
      title: 'Ivory Kurta',
      source: 'wardrobe',
      sourceId: itemId,
    );

    // Local SQLite holds all records with pending sync.
    expect(await SyncService().pendingCount(uid), greaterThan(0));
    expect((await storage.getClothingItem(itemId))?.wearCount, 1);

    // Reconnect and run sync.
    gateway.offline = false;
    final res = await SyncService().syncAll(userId: uid);
    expect(res.success, isTrue);
    expect(res.pendingRemaining, 0);

    // Verify pushed into remote gateway.
    expect(gateway.tables['clothing_items']!.length, 1);
    expect(
      gateway.tables['clothing_items']!.first['category_id'],
      'cat_kurtas_kameez',
    );
    expect(gateway.uploadedImages,
        contains('storage://wardrobe-images/$uid/clothing/$itemId.jpg'));
    expect(gateway.tables['favorites']!.length, 1);
    expect(gateway.tables['saved_outfits']!.length, 1);
    expect(gateway.tables['planned_outfits']!.length, 1);
    expect(gateway.tables['outfit_items']!.length, 2);
    expect(gateway.tables['wear_history']!.length, 1);

    // Delete item and verify deletion syncs to remote & cleans up storage.
    await storage.deleteClothingItem(itemId);
    expect(await storage.getClothingItem(itemId), isNull);
    expect(
      gateway.tables['clothing_items']!.first['deleted_at'],
      isNotNull,
    );
    expect(gateway.deletedImages,
        contains('storage://wardrobe-images/$uid/clothing/$itemId.jpg'));
  });

  test('Auto outfit combinations pair wardrobe items and fill missing slots',
      () {
    final wardrobeOnly = [
      ClothingItem(
        id: 'u-top',
        name: 'White Shirt',
        category: 'Shirts & Tops',
        primaryColor: 'White',
      ),
    ];
    final auto = WardrobeRecommendationService.generateAutoCombinations(
      wardrobeOnly,
      limit: 4,
    );
    expect(auto, isNotEmpty);
    expect(auto.first.items.any((i) => i.id == 'u-top'), isTrue);
    expect(auto.first.items.any(WardrobeRecommendationService.isBottom), isTrue);
    expect(auto.first.items.any(WardrobeRecommendationService.isShoes), isTrue);
  });

  testWidgets('MixMatchScreen swipes tops, bottoms, shoes and saves outfit',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final signup = await AuthService().signUp(
      fullName: 'Mixer User',
      email: 'mixer@example.com',
      password: 'Password123!',
    );
    expect(signup.success, isTrue);

    await tester.pumpWidget(const MaterialApp(home: MixMatchScreen()));
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 120));
    });
    await tester.pumpAndSettle();

    expect(find.text('Swipe & Build Your Outfit'), findsOneWidget);
    expect(find.text('Tops'), findsOneWidget);
    expect(find.text('Bottoms'), findsOneWidget);
    expect(find.text('Shoes'), findsOneWidget);

    await tester.tap(find.byTooltip('Next Tops'));
    await tester.pumpAndSettle();

    final saveBtn = find.text('Save Swiped Outfit');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump();

    final savedCombos = await LocalStorageService().getWardrobeFavorites();
    expect(savedCombos, hasLength(1));
  });
}
