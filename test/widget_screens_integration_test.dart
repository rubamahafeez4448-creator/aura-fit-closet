import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_aura/screens/add_clothes_screen.dart';
import 'package:flutter_aura/screens/clothing_details_screen.dart';
import 'package:flutter_aura/screens/edit_profile_screen.dart';
import 'package:flutter_aura/screens/favorites_screen.dart';
import 'package:flutter_aura/screens/login_screen.dart';
import 'package:flutter_aura/screens/outfit_planner_screen.dart';
import 'package:flutter_aura/screens/wardrobe_screen.dart';
import 'package:flutter_aura/services/auth_service.dart';
import 'package:flutter_aura/services/database_helper.dart';
import 'package:flutter_aura/services/local_storage_service.dart';
import 'package:flutter_aura/services/supabase_service.dart';

Uint8List _loadFallbackTtf() {
  const candidates = [
    r'C:\flutter\bin\cache\artifacts\material_fonts\Roboto-Regular.ttf',
    r'C:\Windows\Fonts\arial.ttf',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file.readAsBytesSync();
    }
  }
  return Uint8List(0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('aura_fit_widget_test_');
    final dbPath = p.join(tempDir.path, DatabaseHelper.databaseName);

    final ttfBytes = _loadFallbackTtf();
    final manifestMap = <String, List<Object>>{
      for (final name in [
        'Lato-Regular.ttf',
        'Lato-Bold.ttf',
        'Lato-SemiBold.ttf',
        'Lato-Italic.ttf',
        'Lato-BoldItalic.ttf',
        'PlayfairDisplay-Regular.ttf',
        'PlayfairDisplay-SemiBold.ttf',
        'PlayfairDisplay-Bold.ttf',
        'PlayfairDisplay-Italic.ttf',
      ])
        'assets/fonts/$name': [
          {'asset': 'assets/fonts/$name'},
        ],
    };
    final manifestBytes =
        const StandardMessageCodec().encodeMessage(manifestMap)!;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
      final key = const StringCodec().decodeMessage(message);
      if (key == 'AssetManifest.bin') {
        return manifestBytes;
      }
      if (key != null && key.endsWith('.ttf')) {
        return ByteData.sublistView(ttfBytes);
      }
      return null;
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );

    SharedPreferences.setMockInitialValues({});
    SupabaseService.disabledForTesting = true;
    AuthService.localAuthenticationEnabledForTests = true;
    await DatabaseHelper().closeForTesting();
    DatabaseHelper.setDatabasePathForTesting(dbPath);
    await DatabaseHelper.initializeDatabaseFactory();
    await DatabaseHelper().database;
  });

  tearDown(() async {
    AuthService.localAuthenticationEnabledForTests = false;
    SupabaseService.disabledForTesting = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    await DatabaseHelper().closeForTesting();
    DatabaseHelper.setDatabasePathForTesting(null);
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  Widget wrap(Widget child) {
    return MaterialApp(key: UniqueKey(), home: child);
  }

  Future<void> pumpRealAsync(WidgetTester tester, {int steps = 8}) async {
    for (var i = 0; i < steps; i++) {
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('Screens read and write SQLite end-to-end', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Ignore pre-existing ListTile-inside-DecoratedBox assertion from HomeScreen's ProfileScreen tab.
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains(
          'ListTile background color or ink splashes may be invisible')) {
        return;
      }
      prevOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = prevOnError);

    // 1. Sign up via LoginScreen UI.
    await tester.pumpWidget(wrap(const LoginScreen(initialTab: 1)));
    await pumpRealAsync(tester);

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), 'Zara Malik');
    await tester.enterText(fields.at(1), 'zara@example.com');
    await tester.enterText(fields.at(2), 'Zara1234!');
    await tester.pump();

    final createBtn = find.text('Create Account');
    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await pumpRealAsync(tester, steps: 10);

    final current = await tester.runAsync(() => AuthService().currentUser());
    expect(current?.email, 'zara@example.com');

    // 2. Add a clothing item via AddClothesScreen UI.
    await tester.pumpWidget(wrap(const AddClothesScreen()));
    await pumpRealAsync(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Clothing Name *'),
      'Emerald Silk Dupatta',
    );
    await tester.tap(find.text('Save'));
    await pumpRealAsync(tester, steps: 8);

    // Verify item is in SQLite and visible in WardrobeScreen.
    await tester.pumpWidget(wrap(const WardrobeScreen()));
    await pumpRealAsync(tester, steps: 8);
    expect(find.text('Emerald Silk Dupatta'), findsOneWidget);

    // 3. View item via ClothingDetailsScreen backed by SQLite.
    final items = await tester
        .runAsync(() => LocalStorageService().getAllClothingItems());
    final added = items!.firstWhere((i) => i.name == 'Emerald Silk Dupatta');
    await tester.pumpWidget(wrap(ClothingDetailsScreen(itemId: added.id)));
    await pumpRealAsync(tester, steps: 8);
    expect(find.text('Emerald Silk Dupatta'), findsAtLeastNWidgets(1));

    // 4. Edit profile & settings via EditProfileScreen UI.
    await tester.pumpWidget(wrap(const EditProfileScreen()));
    await pumpRealAsync(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Full Name'),
      'Zara Malik Updated',
    );
    final fahrBtn = find.text('Fahrenheit (°F)');
    await tester.ensureVisible(fahrBtn);
    await tester.tap(fahrBtn);
    await tester.pump();
    final saveBtn = find.text('Save Changes');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await pumpRealAsync(tester, steps: 8);

    expect(
      await tester.runAsync(() => LocalStorageService().getTempUnit()),
      'F',
    );
    final updatedProfile =
        await tester.runAsync(() => LocalStorageService().getProfile());
    expect(updatedProfile?.fullName, 'Zara Malik Updated');

    // 5. FavoritesScreen renders seeded SQLite favorites.
    await tester.pumpWidget(wrap(const FavoritesScreen()));
    await pumpRealAsync(tester, steps: 8);
    expect(find.text('Outfits (0)'), findsOneWidget);

    // 6. OutfitPlannerScreen loads cleanly.
    await tester.pumpWidget(wrap(const OutfitPlannerScreen()));
    await pumpRealAsync(tester, steps: 8);
    expect(find.text('No outfit plans yet'), findsOneWidget);
  });

  testWidgets('Favorites combinations can be archived, restored, and deleted',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final signup = await tester.runAsync(() => AuthService().signUp(
          fullName: 'Favorites User',
          email: 'favorites@example.com',
          password: 'Password123!',
        ));
    expect(signup?.success, isTrue);
    await tester.runAsync(() => LocalStorageService().saveWardrobeFavorite(
          id: 'combo-test-1',
          name: 'Test Combination',
          clothingItemIds: const ['item-1'],
        ));

    await tester.pumpWidget(wrap(const FavoritesScreen()));
    await pumpRealAsync(tester);
    await tester.tap(find.text('My Combos (1)'));
    await tester.pumpAndSettle();
    await pumpRealAsync(tester);

    expect(find.text('Test Combination'), findsOneWidget);
    await tester.tap(find.byTooltip('Archive combination'));
    await pumpRealAsync(tester);
    expect(
      await tester.runAsync(() => LocalStorageService().getWardrobeFavorites()),
      isEmpty,
    );
    expect(
      (await tester.runAsync(
              () => LocalStorageService().getWardrobeFavorites(archived: true)))!
          .single['name'],
      'Test Combination',
    );

    await tester.tap(find.text('Archived'));
    await tester.pumpAndSettle();
    await pumpRealAsync(tester);
    await tester.tap(find.byTooltip('Restore combination'));
    await pumpRealAsync(tester);
    expect(
      (await tester.runAsync(() => LocalStorageService().getWardrobeFavorites()))!
          .single['name'],
      'Test Combination',
    );

    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    await pumpRealAsync(tester);
    await tester.tap(find.byTooltip('Delete permanently'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Delete permanently'));
    await pumpRealAsync(tester);
    expect(
      await tester.runAsync(() => LocalStorageService().getWardrobeFavorites()),
      isEmpty,
    );
    expect(
      await tester.runAsync(
          () => LocalStorageService().getWardrobeFavorites(archived: true)),
      isEmpty,
    );
  });
}
