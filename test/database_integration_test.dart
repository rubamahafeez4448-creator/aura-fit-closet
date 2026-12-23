import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_db_inspector/flutter_db_inspector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_aura/models/clothing_item.dart';
import 'package:flutter_aura/models/planned_outfit.dart';
import 'package:flutter_aura/models/user_account.dart';
import 'package:flutter_aura/services/auth_service.dart';
import 'package:flutter_aura/services/database_helper.dart';
import 'package:flutter_aura/services/local_storage_service.dart';
import 'package:flutter_aura/services/supabase_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('aura_fit_test_');
    dbPath = p.join(tempDir.path, DatabaseHelper.databaseName);

    // Mock path_provider channel so copyImageToAppStorage writes into tempDir.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'getApplicationDocumentsDirectory') {
          return tempDir.path;
        }
        return tempDir.path;
      },
    );

    SharedPreferences.setMockInitialValues({});
    SupabaseService.disabledForTesting = true;
    AuthService.localAuthenticationEnabledForTests = true;
    await DatabaseHelper().closeForTesting();
    DatabaseHelper.setDatabasePathForTesting(dbPath);
    await DatabaseHelper.initializeDatabaseFactory();
  });

  tearDown(() async {
    AuthService.localAuthenticationEnabledForTests = false;
    SupabaseService.disabledForTesting = false;
    await DatabaseHelper().closeForTesting();
    DatabaseHelper.setDatabasePathForTesting(null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('1. Database initializes with all 9 tables and foreign keys', () async {
    final db = await DatabaseHelper().database;
    expect(db.isOpen, isTrue);

    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final tableNames = tables.map((r) => r['name'] as String).toSet();

    expect(
        tableNames,
        containsAll([
          DatabaseHelper.tableUsers,
          DatabaseHelper.tableUserProfiles,
          DatabaseHelper.tableClothingItems,
          DatabaseHelper.tablePlannedOutfits,
          DatabaseHelper.tableFavorites,
          DatabaseHelper.tableWardrobeFavorites,
          DatabaseHelper.tableWearHistory,
          DatabaseHelper.tableUserPreferences,
          DatabaseHelper.tableLoginHistory,
        ]));

    final fkResult = await db.rawQuery('PRAGMA foreign_keys');
    expect(fkResult.first.values.first, 1);
  });

  test('2. Migrates legacy SharedPreferences data once and preserves login',
      () async {
    const legacyUid = 'legacy-user-1';
    const salt = 'legacySalt==';
    final passwordHash =
        sha256.convert(utf8.encode('$salt::secret123')).toString();

    final legacyUser = UserAccount(
      id: legacyUid,
      fullName: 'Ayesha Khan',
      email: 'ayesha@example.com',
      passwordHash: passwordHash,
      salt: salt,
    );
    final legacyProfile = UserProfile(
      userId: legacyUid,
      fullName: 'Ayesha Khan',
      email: 'ayesha@example.com',
      city: 'Lahore',
      preferredStyle: 'Fusion',
      favoriteColors: const ['Maroon', 'Gold'],
      photoPath: 'assets/images/eastern_01.jpg',
    );
    final legacyItem = ClothingItem(
      id: 'legacy-item-1',
      name: 'Silk Kurta',
      category: 'Kurtas & Kameez',
      primaryColor: 'Maroon',
      season: 'Winter',
      occasions: const ['Party'],
      imagePath: 'assets/images/kurta_02.jpg',
      wearCount: 3,
    );
    final legacyPlan = PlannedOutfit(
      id: 'legacy-plan-1',
      plannedDate: DateTime(2026, 12, 10),
      occasion: 'Wedding / Festive',
      clothingItemIds: const ['legacy-item-1'],
      notes: 'Legacy plan',
      reminderEnabled: true,
      reminderTime: '09:30',
    );
    final legacyCombo = SavedCombo(
      id: 'legacy-combo-1',
      userId: legacyUid,
      name: 'Festive Look',
      clothingItemIds: const ['legacy-item-1'],
      imagePaths: const ['assets/images/kurta_02.jpg'],
      notes: 'Legacy combo',
      isFavorite: true,
    );
    final legacyWear = WearRecord(
      id: 'legacy-wear-1',
      userId: legacyUid,
      title: 'Silk Kurta',
      imagePath: 'assets/images/kurta_02.jpg',
      source: 'wardrobe',
      sourceId: 'legacy-item-1',
    );

    SharedPreferences.setMockInitialValues({
      'aura_users_v2': jsonEncode([legacyUser.toMap()]),
      'profile_$legacyUid': jsonEncode(legacyProfile.toMap()),
      'prefs_$legacyUid': jsonEncode({'city': 'Lahore', 'tempUnit': 'F'}),
      'demo_fav_seeded_$legacyUid': true,
      'clothing_items_$legacyUid': jsonEncode([legacyItem.toMap()]),
      'planned_outfits_$legacyUid': jsonEncode([legacyPlan.toMap()]),
      'favorite_outfit_ids_$legacyUid': jsonEncode([
        {'id': 'outfit_002', 'isDemo': true},
        {'id': 'outfit_003', 'isDemo': false},
      ]),
      'wardrobe_favorites_$legacyUid': jsonEncode([legacyCombo.toMap()]),
      'wear_history_$legacyUid': jsonEncode([legacyWear.toMap()]),
    });

    // Trigger DB init + migration.
    await DatabaseHelper().database;

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('sqlite_migrated_v1'), isTrue);
    // Original SharedPreferences data was preserved, not deleted.
    expect(prefs.getString('aura_users_v2'), isNotNull);

    // Existing migrated user can log in via AuthService.
    final loginRes = await AuthService().login(
      email: 'ayesha@example.com',
      password: 'secret123',
    );
    expect(loginRes.success, isTrue);
    expect(await AuthService().getLoginHistory(), hasLength(1));
    expect(loginRes.user?.id, legacyUid);

    final storage = LocalStorageService();
    final profile = await storage.getProfile();
    expect(profile?.city, 'Lahore');
    expect(profile?.preferredStyle, 'Fusion');
    expect(await storage.getTempUnit(), 'F');
    expect(await storage.getCity(), 'Lahore');

    final items = await storage.getAllClothingItems();
    expect(
        items.any((i) => i.id == 'legacy-item-1' && i.wearCount == 3), isTrue);

    final plans = await storage.getAllPlannedOutfits();
    expect(plans.length, 1);
    expect(plans.first.notes, 'Legacy plan');

    final favIds = await storage.getFavoriteOutfitIds();
    expect(favIds, isNot(contains('outfit_002')));
    expect(favIds, contains('outfit_003'));

    final combos = await storage.getWardrobeFavorites();
    expect(combos.length, 1);
    expect(combos.first['name'], 'Festive Look');

    final history = await storage.getWearHistory();
    expect(history.length, 1);
    expect(history.first.title, 'Silk Kurta');

    // Reopening database does not duplicate migrated rows.
    await DatabaseHelper().closeForTesting();
    await DatabaseHelper().database;
    final plansAfterReopen = await storage.getAllPlannedOutfits();
    expect(plansAfterReopen.length, 1);
    final historyAfterReopen = await storage.getWearHistory();
    expect(historyAfterReopen.length, 1);
  });

  test('Local sign-up converts a cached remote placeholder account', () async {
    const userId = '00000000-0000-4000-8000-000000000001';
    const email = 'local-conversion@example.com';
    final db = DatabaseHelper();
    final auth = AuthService();
    final prefs = await SharedPreferences.getInstance();

    await db.insertUser(UserAccount(
      id: userId,
      fullName: 'Remote User',
      email: email,
      passwordHash: '',
      salt: '',
    ));
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('session_user_id', userId);

    expect(await auth.currentUser(), isNull);
    expect(prefs.getBool('isLoggedIn'), isFalse);
    expect(prefs.getString('session_user_id'), isNull);

    final signUp = await auth.signUp(
      fullName: 'Local User',
      email: email,
      password: 'Password123!',
    );
    expect(signUp.success, isTrue);
    expect(signUp.user?.id, userId);
    expect((await auth.currentUser())?.id, userId);

    await auth.logout();
    expect(await auth.currentUser(), isNull);
    final login = await auth.login(
      email: email,
      password: 'Password123!',
    );
    expect(login.success, isTrue);
    expect(login.user?.fullName, 'Local User');
    expect((await auth.currentUser())?.id, userId);
  });

  test('App authentication does not silently fall back to local accounts',
      () async {
    AuthService.localAuthenticationEnabledForTests = false;

    final signUp = await AuthService().signUp(
      fullName: 'Cloud Account',
      email: 'cloud-account@example.com',
      password: 'Password123!',
    );
    final login = await AuthService().login(
      email: 'cloud-account@example.com',
      password: 'Password123!',
    );

    expect(signUp.success, isFalse);
    expect(signUp.message, contains('SUPABASE_URL'));
    expect(login.success, isFalse);
    expect(login.message, contains('SUPABASE_URL'));
    expect(await DatabaseHelper().getUserByEmail('cloud-account@example.com'),
        isNull);
  });

  test('Supabase account caching adopts legacy data under the Auth user ID',
      () async {
    const oldId = 'legacy-local-id';
    const newId = '00000000-0000-4000-8000-000000000002';
    const email = 'legacy-move@example.com';
    final db = DatabaseHelper();
    await db.insertUser(UserAccount(
      id: oldId,
      fullName: 'Legacy Name',
      email: email,
      passwordHash: 'old-hash',
      salt: 'old-salt',
    ));
    await db.insertClothingItem(
      oldId,
      ClothingItem(
        id: 'legacy-item',
        name: 'Saved Jacket',
        category: 'Jackets',
        primaryColor: 'Blue',
      ),
    );

    await db.cacheSupabaseUser(UserAccount(
      id: newId,
      fullName: 'Supabase Name',
      email: email,
      passwordHash: '',
      salt: '',
    ));

    expect(await db.getUserById(oldId), isNull);
    final cachedUser = await db.getUserById(newId);
    expect(cachedUser?.fullName, 'Supabase Name');
    expect(cachedUser?.passwordHash, isEmpty);
    final movedItem = await db.getClothingItemById(newId, 'legacy-item');
    expect(movedItem?.name, 'Saved Jacket');
  });

  test(
      '3. Signup, Login, Profile, Preferences, Wardrobe CRUD, Images & Restart',
      () async {
    final auth = AuthService();
    final storage = LocalStorageService();

    final signUpRes = await auth.signUp(
      fullName: 'Sara Ali',
      email: 'sara@example.com',
      password: 'Password123!',
    );
    expect(signUpRes.success, isTrue);
    expect(await storage.getCity(), isEmpty);
    expect(await storage.getFavoriteOutfitIds(), isEmpty);
    await storage.setCity('Sahiwal');
    expect(await storage.getCity(), 'Sahiwal');
    await storage.setCity('Karachi');
    await auth.logout();
    final relogin = await auth.login(
      email: 'sara@example.com',
      password: 'Password123!',
    );
    expect(relogin.success, isTrue);
    expect(await storage.getCity(), 'Karachi');

    // Duplicate email fails.
    final dupRes = await auth.signUp(
      fullName: 'Sara Ali',
      email: 'sara@example.com',
      password: 'Password123!',
    );
    expect(dupRes.success, isFalse);

    // Wrong password fails.
    final badLogin = await auth.login(
      email: 'sara@example.com',
      password: 'wrong',
    );
    expect(badLogin.success, isFalse);

    // Valid login succeeds.
    final goodLogin = await auth.login(
      email: 'sara@example.com',
      password: 'Password123!',
    );
    expect(goodLogin.success, isTrue);
    expect(await storage.getAllClothingItems(), isEmpty);
    expect(await auth.getLoginHistory(), hasLength(2));

    final incorrectCurrentPassword = await auth.updatePassword(
      oldPassword: 'WrongPassword1!',
      newPassword: 'NewPassword123!',
    );
    expect(incorrectCurrentPassword.success, isFalse);
    final passwordUpdate = await auth.updatePassword(
      oldPassword: 'Password123!',
      newPassword: 'NewPassword123!',
    );
    expect(passwordUpdate.success, isTrue);

    await auth.logout();
    expect(
      (await auth.login(
        email: 'sara@example.com',
        password: 'Password123!',
      ))
          .success,
      isFalse,
    );
    expect(
      (await auth.login(
        email: 'sara@example.com',
        password: 'NewPassword123!',
      ))
          .success,
      isTrue,
    );
    expect(await auth.getLoginHistory(), hasLength(3));

    // Update profile and preferences.
    final initialProfile = await storage.getProfile();
    expect(initialProfile, isNotNull);
    await storage.saveProfile(initialProfile!.copyWith(
      city: 'Islamabad',
      preferredStyle: 'Western',
      favoriteColors: const ['Black', 'White'],
    ));
    await storage.setCity('Islamabad');
    await storage.setTempUnit('F');

    // Persist an image file via savePickedImage.
    final pickedSource = File(p.join(tempDir.path, 'picked_top.jpg'));
    await pickedSource.writeAsBytes([1, 2, 3, 4, 5]);
    final savedImagePath =
        await storage.savePickedImage(XFile(pickedSource.path));
    expect(savedImagePath, contains('wardrobe_images'));
    expect(await File(savedImagePath).exists(), isTrue);

    // Add clothing item.
    final item = ClothingItem(
      id: 'item-sara-1',
      name: 'Cream Linen Shirt',
      category: 'Shirts & Tops',
      primaryColor: 'Cream',
      season: 'Summer',
      occasions: const ['Casual', 'Office / Formal'],
      notes: 'Breathable linen',
      imagePath: savedImagePath,
    );
    await storage.insertClothingItem(item);

    // Mark worn -> inserts wear_history & increments wear_count.
    await storage.markWorn(
      title: item.name,
      imagePath: savedImagePath,
      source: 'wardrobe',
      sourceId: item.id,
    );

    // Simulate full app restart by closing & reopening SQLite database.
    await DatabaseHelper().closeForTesting();
    await DatabaseHelper().database;

    final restoredProfile = await storage.getProfile();
    expect(restoredProfile?.city, 'Islamabad');
    expect(restoredProfile?.preferredStyle, 'Western');
    expect(restoredProfile?.favoriteColors, ['Black', 'White']);
    expect(await storage.getTempUnit(), 'F');

    final restoredItem = await storage.getClothingItem('item-sara-1');
    expect(restoredItem, isNotNull);
    expect(restoredItem!.name, 'Cream Linen Shirt');
    expect(restoredItem.imagePath, savedImagePath);
    expect(await File(restoredItem.imagePath).exists(), isTrue);
    expect(restoredItem.wearCount, 1);
    expect(restoredItem.lastWorn, isNotNull);

    // Edit item & preserve wearCount.
    await storage.updateClothingItem(restoredItem.copyWith(
      name: 'Ivory Linen Shirt',
      notes: 'Updated notes',
    ));
    final editedItem = await storage.getClothingItem('item-sara-1');
    expect(editedItem?.name, 'Ivory Linen Shirt');
    expect(editedItem?.wearCount, 1);

    // Search & filter.
    final searchRes = await storage.searchClothingItems('Ivory');
    expect(searchRes.any((i) => i.id == 'item-sara-1'), isTrue);

    // Delete item -> removes from DB & deletes copied image file.
    await storage.deleteClothingItem('item-sara-1');
    final afterDelete = await DatabaseHelper()
        .getClothingItemById(signUpRes.user!.id, 'item-sara-1');
    expect(afterDelete, isNull);
    expect(await File(savedImagePath).exists(), isFalse);
  });

  test('4. Favorites, Planned Outfits & Multi-User Isolation', () async {
    final auth = AuthService();
    final storage = LocalStorageService();

    // User A signs up and saves private data.
    final userA = await auth.signUp(
      fullName: 'User A',
      email: 'usera@example.com',
      password: 'PasswordA1!',
    );
    expect(userA.success, isTrue);
    expect(await storage.getFavoriteOutfitIds(), isEmpty);

    await storage.insertClothingItem(ClothingItem(
      id: 'item-a-1',
      name: 'User A Jacket',
      category: 'Sweaters & Jackets',
      primaryColor: 'Black',
    ));
    await storage.addFavoriteOutfitId('outfit_003');
    await storage.saveWardrobeFavorite(
      id: 'combo-a-1',
      name: 'User A Combo',
      clothingItemIds: const ['item-a-1'],
      notes: 'Private combo',
    );
    expect((await storage.getWardrobeFavorites()).length, 1);
    await storage.setWardrobeFavoriteArchived('combo-a-1', archived: true);
    expect(await storage.getWardrobeFavorites(), isEmpty);
    expect(
      (await storage.getWardrobeFavorites(archived: true)).single['name'],
      'User A Combo',
    );
    await storage.setWardrobeFavoriteArchived('combo-a-1', archived: false);
    expect((await storage.getWardrobeFavorites()).length, 1);
    final planA = PlannedOutfit(
      id: 'plan-a-1',
      plannedDate: DateTime.now().add(const Duration(days: 1)),
      occasion: 'Office / Formal',
      clothingItemIds: const ['item-a-1'],
      notes: 'User A meeting',
    );
    await storage.insertPlannedOutfit(planA);
    await storage.updatePlannedOutfit(planA.copyWith(notes: 'Updated meeting'));

    final plansA = await storage.getAllPlannedOutfits();
    expect(plansA.length, 1);
    expect(plansA.first.notes, 'Updated meeting');

    // Switch to User B.
    await auth.logout();
    final userB = await auth.signUp(
      fullName: 'User B',
      email: 'userb@example.com',
      password: 'PasswordB1!',
    );
    expect(userB.success, isTrue);

    final itemsB = await storage.getAllClothingItems();
    expect(itemsB.any((i) => i.id == 'item-a-1'), isFalse);
    expect(await storage.getAllPlannedOutfits(), isEmpty);
    expect(await storage.getWardrobeFavorites(), isEmpty);
    expect(await storage.isOutfitFavorite('outfit_003'), isFalse);
    expect(await storage.getWearHistory(), isEmpty);
    expect(await auth.getLoginHistory(), isEmpty);
    final profileB = await storage.getProfile();
    expect(profileB?.email, 'userb@example.com');

    // Switch back to User A and verify data isolation + deletion.
    await auth.logout();
    await auth.login(email: 'usera@example.com', password: 'PasswordA1!');
    expect(await auth.getLoginHistory(), hasLength(1));
    expect((await storage.getAllPlannedOutfits()).length, 1);
    expect(await storage.isOutfitFavorite('outfit_003'), isTrue);

    await storage.removeFavoriteOutfitId('outfit_003');
    expect(await storage.isOutfitFavorite('outfit_003'), isFalse);

    await storage.deleteWardrobeFavorite('combo-a-1');
    expect(await storage.getWardrobeFavorites(), isEmpty);
    expect(await storage.getWardrobeFavorites(archived: true), isEmpty);

    await storage.deletePlannedOutfit('plan-a-1');
    expect(await storage.getAllPlannedOutfits(), isEmpty);
  });

  test(
      '5. Flutter DB Inspector connects and sees schema, inserts, updates, deletes',
      () async {
    DbInspector.initialize(enabled: true);
    await DatabaseHelper().database;

    Future<Map<String, Object?>> callInspector(
      String method, [
      Map<String, Object?> params = const {},
    ]) async {
      final resp = await DbInspector.router.handle(
        InspectorRequest(requestId: 'test', method: method, params: params),
      );
      expect(resp.success, isTrue, reason: 'Inspector call $method failed');
      return (resp as InspectorSuccess).result;
    }

    final status = await callInspector(Methods.inspectorStatus);
    expect(status['mode'], 'fullAccess');

    final dbList = await callInspector(Methods.databaseList);
    final databases = dbList['databases'] as List;
    expect(databases.any((d) => (d as Map)['id'] == 'aura_fit_closet'), isTrue);

    final schema = await callInspector(
      Methods.schemaList,
      {'databaseId': 'aura_fit_closet'},
    );
    final entities = (schema['entities'] as List)
        .map((e) => (e as Map)['name'] as String)
        .toSet();
    expect(
        entities,
        containsAll([
          'users',
          'user_profiles',
          'clothing_items',
          'planned_outfits',
          'favorites',
          'wardrobe_favorites',
          'wear_history',
          'user_preferences',
          'login_history',
        ]));

    final tableSchema = await callInspector(
      Methods.schemaTable,
      {'databaseId': 'aura_fit_closet', 'table': 'clothing_items'},
    );
    final cols = ((tableSchema['schema'] as Map)['columns'] as List)
        .map((c) => (c as Map)['name'] as String)
        .toList();
    expect(cols,
        containsAll(['id', 'user_id', 'name', 'category', 'primary_color']));

    // Sign up & insert item, then inspect via DbInspector.
    final auth = AuthService();
    await auth.signUp(
      fullName: 'Inspector User',
      email: 'inspector@example.com',
      password: 'Password123!',
    );
    final storage = LocalStorageService();
    final item = ClothingItem(
      id: 'insp-item-1',
      name: 'Denim Jacket',
      category: 'Sweaters & Jackets',
      primaryColor: 'Navy Blue',
    );
    await storage.insertClothingItem(item);

    var rowsRes = await callInspector(
      Methods.rowsQuery,
      {'databaseId': 'aura_fit_closet', 'table': 'clothing_items'},
    );
    var rows = rowsRes['rows'] as List;
    expect(rows.length, 1);
    final nameIdx = cols.indexOf('name');
    expect((rows.first as Map)['values'][nameIdx], 'Denim Jacket');

    // Update item & verify Inspector reflects updated row with no duplicate.
    await storage
        .updateClothingItem(item.copyWith(name: 'Washed Denim Jacket'));
    rowsRes = await callInspector(
      Methods.rowsQuery,
      {'databaseId': 'aura_fit_closet', 'table': 'clothing_items'},
    );
    rows = rowsRes['rows'] as List;
    expect(rows.length, 1);
    expect((rows.first as Map)['values'][nameIdx], 'Washed Denim Jacket');

    // Delete item & verify Inspector reflects deletion.
    await storage.deleteClothingItem('insp-item-1');
    rowsRes = await callInspector(
      Methods.rowsQuery,
      {'databaseId': 'aura_fit_closet', 'table': 'clothing_items'},
    );
    rows = rowsRes['rows'] as List;
    expect(rows, isEmpty);
  });
}
