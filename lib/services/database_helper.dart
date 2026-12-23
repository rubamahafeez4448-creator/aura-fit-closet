import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show kDebugMode, kIsWeb, visibleForTesting;
import 'package:flutter_db_inspector/flutter_db_inspector.dart';
import 'package:flutter_db_inspector_sqlite/flutter_db_inspector_sqlite.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:uuid/uuid.dart';

import '../models/clothing_item.dart';
import '../models/login_history_entry.dart';
import '../models/planned_outfit.dart';
import '../models/user_account.dart';

/// Central SQLite database helper for Aura Fit Closet (`aura_fit_closet.db`).
/// Supports Android, iOS, macOS (native sqflite), Windows/Linux/tests
/// (`sqflite_common_ffi`), and Flutter Web / Chrome (`sqflite_common_ffi_web`).
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static const String databaseName = 'aura_fit_closet.db';
  static const int databaseVersion = 4;

  // Table names
  static const String tableUsers = 'users';
  static const String tableUserProfiles = 'user_profiles';
  static const String tableClothingItems = 'clothing_items';
  static const String tablePlannedOutfits = 'planned_outfits';
  static const String tableFavorites = 'favorites';
  static const String tableWardrobeFavorites = 'wardrobe_favorites';
  static const String tableWearHistory = 'wear_history';
  static const String tableUserPreferences = 'user_preferences';
  static const String tableLoginHistory = 'login_history';
  static const String tableOutfitItems = 'outfit_items';

  static const String _migrationFlagKey = 'sqlite_migrated_v1';

  static bool _factoryInitialized = false;
  static String? _overrideDbPath;

  Database? _database;
  Future<Database>? _openingFuture;
  Future<void>? _migrationFuture;

  /// Initializes the platform-appropriate sqflite `databaseFactory`.
  /// Safe to call multiple times.
  static Future<void> initializeDatabaseFactory() async {
    if (_factoryInitialized) return;
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    } else if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _factoryInitialized = true;
  }

  /// Overrides the database path for isolated unit/integration tests.
  @visibleForTesting
  static void setDatabasePathForTesting(String? path) {
    _overrideDbPath = path;
  }

  /// Closes and resets the cached database handle (for testing).
  @visibleForTesting
  Future<void> closeForTesting() async {
    if (kDebugMode) {
      DbInspector.unregisterDatabase('aura_fit_closet');
    }
    await _database?.close();
    _database = null;
    _openingFuture = null;
    _migrationFuture = null;
  }

  /// Returns the singleton SQLite [Database] instance, creating tables and
  /// running one-time SharedPreferences migration on first access.
  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      await _ensureMigrated(_database!);
      return _database!;
    }
    _openingFuture ??= _openAndMigrate();
    try {
      return await _openingFuture!;
    } catch (e) {
      _openingFuture = null;
      rethrow;
    }
  }

  Future<Database> _openAndMigrate() async {
    await initializeDatabaseFactory();
    final dbPath = await _resolveDatabasePath();
    final db = await openDatabase(
      dbPath,
      version: databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    _database = db;
    await _ensureMigrated(db);
    if (kDebugMode) {
      DbInspector.registerDatabase(
        name: 'aura_fit_closet',
        adapter: SqliteAdapter(db),
      );
    }
    return db;
  }

  Future<String> _resolveDatabasePath() async {
    if (_overrideDbPath != null) return _overrideDbPath!;
    if (kIsWeb) {
      // On web, relative database name is stored in IndexedDB via sqflite_sw.js.
      return databaseName;
    }
    final dir = await getDatabasesPath();
    return p.join(dir, databaseName);
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableUsers (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableUserProfiles (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL UNIQUE,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL,
        city TEXT NOT NULL DEFAULT '',
        preferred_style TEXT NOT NULL DEFAULT 'Eastern',
        favorite_colors TEXT NOT NULL DEFAULT '[]',
        photo_path TEXT NOT NULL DEFAULT '',
        remote_photo_path TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        last_synced_at TEXT,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableClothingItems (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        category_id TEXT NOT NULL DEFAULT '',
        subcategory TEXT NOT NULL DEFAULT '',
        primary_color TEXT NOT NULL,
        secondary_color TEXT NOT NULL DEFAULT '',
        season TEXT NOT NULL DEFAULT 'All',
        occasions TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        image_path TEXT NOT NULL DEFAULT '',
        remote_image_path TEXT NOT NULL DEFAULT '',
        image_url TEXT NOT NULL DEFAULT '',
        date_added TEXT NOT NULL,
        updated_at TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT,
        is_demo INTEGER NOT NULL DEFAULT 0,
        wear_count INTEGER NOT NULL DEFAULT 0,
        last_worn TEXT,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_clothing_items_user ON $tableClothingItems (user_id)',
    );

    await db.execute('''
      CREATE TABLE $tablePlannedOutfits (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        planned_date TEXT NOT NULL,
        occasion TEXT NOT NULL,
        season TEXT NOT NULL DEFAULT 'All',
        clothing_item_ids TEXT NOT NULL DEFAULT '',
        catalog_outfit_id TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        reminder_enabled INTEGER NOT NULL DEFAULT 0,
        reminder_time TEXT NOT NULL DEFAULT '08:00',
        updated_at TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_planned_outfits_user ON $tablePlannedOutfits (user_id)',
    );

    await db.execute('''
      CREATE TABLE $tableFavorites (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        outfit_id TEXT NOT NULL,
        is_demo INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT,
        UNIQUE (user_id, outfit_id),
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_favorites_user ON $tableFavorites (user_id)',
    );

    await db.execute('''
      CREATE TABLE $tableWardrobeFavorites (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        occasion TEXT NOT NULL DEFAULT '',
        season TEXT NOT NULL DEFAULT 'All',
        clothing_item_ids TEXT NOT NULL DEFAULT '',
        image_paths TEXT NOT NULL DEFAULT '[]',
        notes TEXT NOT NULL DEFAULT '',
        is_favorite INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_wardrobe_favorites_user ON $tableWardrobeFavorites (user_id)',
    );

    await db.execute('''
      CREATE TABLE $tableWearHistory (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        image_path TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT 'catalog',
        source_id TEXT NOT NULL DEFAULT '',
        worn_at TEXT NOT NULL,
        updated_at TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_wear_history_user ON $tableWearHistory (user_id)',
    );

    await db.execute('''
      CREATE TABLE $tableUserPreferences (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL UNIQUE,
        city TEXT NOT NULL DEFAULT '',
        temperature_unit TEXT NOT NULL DEFAULT 'C',
        demo_fav_seeded INTEGER NOT NULL DEFAULT 0,
        use_current_location_weather INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        last_synced_at TEXT,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await _createLoginHistoryTable(db);
    await _createOutfitItemsTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.delete(tableClothingItems, where: 'is_demo = 1');
      await db.delete(tableFavorites, where: 'is_demo = 1');
    }
    if (oldVersion < 3) {
      await _createLoginHistoryTable(db);
    }
    if (oldVersion < 4) {
      await _upgradeToV4(db);
    }
  }

  Future<void> _createOutfitItemsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableOutfitItems (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        outfit_id TEXT NOT NULL,
        outfit_type TEXT NOT NULL,
        clothing_item_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_outfit_items_user_outfit '
      'ON $tableOutfitItems (user_id, outfit_type, outfit_id)',
    );
  }

  Future<void> _upgradeToV4(Database db) async {
    await _addColumnIfMissing(db, tableUserProfiles, 'remote_photo_path', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableUserProfiles, 'updated_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableUserProfiles, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
    await _addColumnIfMissing(db, tableUserProfiles, 'last_synced_at', 'TEXT');

    await _addColumnIfMissing(db, tableUserPreferences, 'use_current_location_weather', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, tableUserPreferences, 'updated_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableUserPreferences, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
    await _addColumnIfMissing(db, tableUserPreferences, 'last_synced_at', 'TEXT');

    await _addColumnIfMissing(db, tableClothingItems, 'category_id', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableClothingItems, 'subcategory', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableClothingItems, 'remote_image_path', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableClothingItems, 'image_url', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableClothingItems, 'updated_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableClothingItems, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
    await _addColumnIfMissing(db, tableClothingItems, 'is_deleted', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, tableClothingItems, 'last_synced_at', 'TEXT');

    await _addColumnIfMissing(db, tablePlannedOutfits, 'season', "TEXT NOT NULL DEFAULT 'All'");
    await _addColumnIfMissing(db, tablePlannedOutfits, 'updated_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tablePlannedOutfits, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
    await _addColumnIfMissing(db, tablePlannedOutfits, 'is_deleted', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, tablePlannedOutfits, 'last_synced_at', 'TEXT');

    await _addColumnIfMissing(db, tableFavorites, 'created_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableFavorites, 'updated_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableFavorites, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
    await _addColumnIfMissing(db, tableFavorites, 'is_deleted', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, tableFavorites, 'last_synced_at', 'TEXT');

    await _addColumnIfMissing(db, tableWardrobeFavorites, 'occasion', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableWardrobeFavorites, 'season', "TEXT NOT NULL DEFAULT 'All'");
    await _addColumnIfMissing(db, tableWardrobeFavorites, 'updated_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableWardrobeFavorites, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
    await _addColumnIfMissing(db, tableWardrobeFavorites, 'is_deleted', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, tableWardrobeFavorites, 'last_synced_at', 'TEXT');

    await _addColumnIfMissing(db, tableWearHistory, 'updated_at', "TEXT NOT NULL DEFAULT ''");
    await _addColumnIfMissing(db, tableWearHistory, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
    await _addColumnIfMissing(db, tableWearHistory, 'is_deleted', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, tableWearHistory, 'last_synced_at', 'TEXT');

    await _createOutfitItemsTable(db);
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _createLoginHistoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE $tableLoginHistory (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        logged_in_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_login_history_user_time '
      'ON $tableLoginHistory (user_id, logged_in_at DESC)',
    );
  }

  // ─── SHARED PREFERENCES -> SQLITE MIGRATION ────────────────────────────────

  Future<void> _ensureMigrated(Database db) {
    _migrationFuture ??= _migrateFromSharedPreferences(db);
    return _migrationFuture!;
  }

  /// Migrates legacy SharedPreferences JSON data into SQLite once without
  /// deleting or overwriting the original SharedPreferences keys.
  Future<void> _migrateFromSharedPreferences(Database db) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_migrationFlagKey) == true) return;

      final rawUsers = prefs.getString('aura_users_v2');
      if (rawUsers != null && rawUsers.isNotEmpty) {
        final decodedUsers = jsonDecode(rawUsers);
        if (decodedUsers is List) {
          await db.transaction((txn) async {
            for (final entry in decodedUsers) {
              if (entry is! Map) continue;
              final userMap = Map<String, dynamic>.from(entry);
              final account = UserAccount.fromMap(userMap);

              await txn.insert(
                tableUsers,
                _userToRow(account),
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );

              // Profile
              final rawProfile = prefs.getString('profile_${account.id}');
              if (rawProfile != null && rawProfile.isNotEmpty) {
                final profileObj = jsonDecode(rawProfile);
                if (profileObj is Map) {
                  final profile = UserProfile.fromMap(
                    Map<String, dynamic>.from(profileObj),
                  );
                  await txn.insert(
                    tableUserProfiles,
                    _profileToRow(profile),
                    conflictAlgorithm: ConflictAlgorithm.ignore,
                  );
                }
              }

              // Preferences & demo seeded flag
              final rawPrefs = prefs.getString('prefs_${account.id}');
              String city = '';
              String tempUnit = 'C';
              if (rawPrefs != null && rawPrefs.isNotEmpty) {
                final prefsObj = jsonDecode(rawPrefs);
                if (prefsObj is Map) {
                  city = (prefsObj['city'] as String?) ?? '';
                  tempUnit = (prefsObj['tempUnit'] as String?) ?? 'C';
                }
              }
              final seeded =
                  prefs.getBool('demo_fav_seeded_${account.id}') ?? false;
              await txn.insert(
                tableUserPreferences,
                {
                  'id': account.id,
                  'user_id': account.id,
                  'city': city,
                  'temperature_unit': tempUnit,
                  'demo_fav_seeded': seeded ? 1 : 0,
                },
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );

              // Clothing items
              final rawItems = prefs.getString('clothing_items_${account.id}');
              if (rawItems != null && rawItems.isNotEmpty) {
                final itemsObj = jsonDecode(rawItems);
                if (itemsObj is List) {
                  for (final rawItem in itemsObj) {
                    if (rawItem is! Map) continue;
                    final item = ClothingItem.fromMap(
                      Map<String, dynamic>.from(rawItem),
                    );
                    await txn.insert(
                      tableClothingItems,
                      _clothingItemToRow(account.id, item),
                      conflictAlgorithm: ConflictAlgorithm.ignore,
                    );
                  }
                }
              }

              // Planned outfits
              final rawPlans = prefs.getString('planned_outfits_${account.id}');
              if (rawPlans != null && rawPlans.isNotEmpty) {
                final plansObj = jsonDecode(rawPlans);
                if (plansObj is List) {
                  for (final rawPlan in plansObj) {
                    if (rawPlan is! Map) continue;
                    final plan = PlannedOutfit.fromMap(
                      Map<String, dynamic>.from(rawPlan),
                    );
                    await txn.insert(
                      tablePlannedOutfits,
                      _plannedOutfitToRow(account.id, plan),
                      conflictAlgorithm: ConflictAlgorithm.ignore,
                    );
                  }
                }
              }

              // Favorite catalog outfits
              final rawFavs =
                  prefs.getString('favorite_outfit_ids_${account.id}');
              if (rawFavs != null && rawFavs.isNotEmpty) {
                final favsObj = jsonDecode(rawFavs);
                if (favsObj is List) {
                  for (final rawFav in favsObj) {
                    if (rawFav is! Map) continue;
                    final outfitId = rawFav['id']?.toString() ?? '';
                    if (outfitId.isEmpty) continue;
                    final isDemo =
                        rawFav['isDemo'] == true || rawFav['isDemo'] == 1;
                    await txn.insert(
                      tableFavorites,
                      {
                        'id': '${account.id}_$outfitId',
                        'user_id': account.id,
                        'outfit_id': outfitId,
                        'is_demo': isDemo ? 1 : 0,
                      },
                      conflictAlgorithm: ConflictAlgorithm.ignore,
                    );
                  }
                }
              }

              // Wardrobe combinations
              final rawWardrobeFavs =
                  prefs.getString('wardrobe_favorites_${account.id}');
              if (rawWardrobeFavs != null && rawWardrobeFavs.isNotEmpty) {
                final wFavsObj = jsonDecode(rawWardrobeFavs);
                if (wFavsObj is List) {
                  for (final rawCombo in wFavsObj) {
                    if (rawCombo is! Map) continue;
                    final comboMap = Map<String, dynamic>.from(rawCombo);
                    comboMap['userId'] ??= account.id;
                    final combo = SavedCombo.fromMap(comboMap);
                    await txn.insert(
                      tableWardrobeFavorites,
                      _savedComboToRow(combo),
                      conflictAlgorithm: ConflictAlgorithm.ignore,
                    );
                  }
                }
              }

              // Wear history
              final rawHistory = prefs.getString('wear_history_${account.id}');
              if (rawHistory != null && rawHistory.isNotEmpty) {
                final historyObj = jsonDecode(rawHistory);
                if (historyObj is List) {
                  for (final rawRecord in historyObj) {
                    if (rawRecord is! Map) continue;
                    final recordMap = Map<String, dynamic>.from(rawRecord);
                    recordMap['userId'] ??= account.id;
                    final record = WearRecord.fromMap(recordMap);
                    await txn.insert(
                      tableWearHistory,
                      _wearRecordToRow(record),
                      conflictAlgorithm: ConflictAlgorithm.ignore,
                    );
                  }
                }
              }
            }
          });
        }
      }

      await prefs.setBool(_migrationFlagKey, true);
    } catch (_) {
      // Allow retry if migration failed before setting flag.
      _migrationFuture = null;
      rethrow;
    }
  }

  // ─── USERS CRUD ────────────────────────────────────────────────────────────

  Future<void> insertUser(UserAccount user) async {
    try {
      final db = await database;
      await db.insert(
        tableUsers,
        _userToRow(user),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to insert user: $e');
    }
  }

  /// Stores the Supabase identity locally and moves matching legacy local
  /// account data to the Supabase ID without discarding the user's wardrobe.
  Future<void> cacheSupabaseUser(UserAccount user) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final byId = await txn.query(
          tableUsers,
          where: 'id = ?',
          whereArgs: [user.id],
          limit: 1,
        );
        if (byId.isNotEmpty) {
          await txn.update(
            tableUsers,
            _userToRow(user),
            where: 'id = ?',
            whereArgs: [user.id],
          );
          return;
        }

        final byEmail = await txn.query(
          tableUsers,
          where: 'LOWER(email) = ?',
          whereArgs: [user.email.trim().toLowerCase()],
          limit: 1,
        );
        if (byEmail.isEmpty) {
          await txn.insert(tableUsers, _userToRow(user));
          return;
        }

        final oldId = byEmail.first['id'] as String;
        await txn.update(
          tableUsers,
          {'email': 'legacy-$oldId@migration.invalid'},
          where: 'id = ?',
          whereArgs: [oldId],
        );
        await txn.insert(tableUsers, _userToRow(user));

        for (final table in [
          tableClothingItems,
          tablePlannedOutfits,
          tableFavorites,
          tableWardrobeFavorites,
          tableWearHistory,
          tableUserPreferences,
          tableLoginHistory,
          tableOutfitItems,
        ]) {
          await txn.update(
            table,
            {'user_id': user.id},
            where: 'user_id = ?',
            whereArgs: [oldId],
          );
        }
        await txn.update(
          tableUserProfiles,
          {'id': user.id, 'user_id': user.id},
          where: 'user_id = ?',
          whereArgs: [oldId],
        );
        await txn.update(
          tableUserPreferences,
          {'id': user.id},
          where: 'id = ?',
          whereArgs: [oldId],
        );
        await txn.delete(tableUsers, where: 'id = ?', whereArgs: [oldId]);
      });
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to cache Supabase user: $e');
    }
  }

  Future<UserAccount?> getUserById(String id) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableUsers,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return _userFromRow(rows.first);
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to fetch user by id: $e');
    }
  }

  Future<UserAccount?> getUserByEmail(String email) async {
    try {
      final db = await database;
      final normalized = email.trim().toLowerCase();
      final rows = await db.query(
        tableUsers,
        where: 'LOWER(email) = ?',
        whereArgs: [normalized],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return _userFromRow(rows.first);
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to fetch user by email: $e');
    }
  }

  Future<List<UserAccount>> getAllUsers() async {
    try {
      final db = await database;
      final rows = await db.query(tableUsers, orderBy: 'created_at ASC');
      return rows.map(_userFromRow).toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to fetch users: $e');
    }
  }

  Future<void> updateUser(UserAccount user) async {
    try {
      final db = await database;
      await db.update(
        tableUsers,
        _userToRow(user),
        where: 'id = ?',
        whereArgs: [user.id],
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to update user: $e');
    }
  }

  Future<void> deleteUser(String id) async {
    try {
      final db = await database;
      await db.delete(
        tableUsers,
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to delete user: $e');
    }
  }

  Future<void> insertLoginHistory(String userId) async {
    try {
      final db = await database;
      await db.insert(tableLoginHistory, {
        'id': const Uuid().v4(),
        'user_id': userId,
        'logged_in_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to record login history: $e');
    }
  }

  Future<List<LoginHistoryEntry>> getLoginHistory(String userId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableLoginHistory,
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'logged_in_at DESC, rowid DESC',
        limit: 100,
      );
      return rows
          .map((row) => LoginHistoryEntry(
                id: row['id'] as String,
                userId: row['user_id'] as String,
                loggedInAt: DateTime.parse(row['logged_in_at'] as String),
              ))
          .toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load login history: $e');
    }
  }

  // ─── USER PROFILES CRUD ────────────────────────────────────────────────────

  Future<void> upsertProfile(
    UserProfile profile, {
    String syncStatus = 'pending',
    String? remotePhotoPath,
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final existingRows = await txn.query(
          tableUserProfiles,
          columns: ['remote_photo_path', 'last_synced_at'],
          where: 'user_id = ?',
          whereArgs: [profile.userId],
          limit: 1,
        );
        final existingRemotePhoto = existingRows.isNotEmpty
            ? (existingRows.first['remote_photo_path'] as String? ?? '')
            : '';
        final existingLastSynced = existingRows.isNotEmpty
            ? existingRows.first['last_synced_at'] as String?
            : null;
        final row = _profileToRow(profile);
        row['remote_photo_path'] = remotePhotoPath ?? existingRemotePhoto;
        row['sync_status'] = syncStatus;
        if (lastSyncedAt != null || existingLastSynced != null) {
          row['last_synced_at'] = lastSyncedAt ?? existingLastSynced;
        }
        await txn.insert(
          tableUserProfiles,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.update(
          tableUsers,
          {
            'full_name': profile.fullName,
            'email': profile.email,
          },
          where: 'id = ?',
          whereArgs: [profile.userId],
        );
      });
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to save profile: $e');
    }
  }

  Future<UserProfile?> getProfile(String userId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableUserProfiles,
        where: 'user_id = ?',
        whereArgs: [userId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return _profileFromRow(rows.first);
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load profile: $e');
    }
  }

  Future<void> deleteProfile(String userId) async {
    try {
      final db = await database;
      await db.delete(
        tableUserProfiles,
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to delete profile: $e');
    }
  }

  // ─── USER PREFERENCES CRUD ─────────────────────────────────────────────────

  Future<Map<String, dynamic>?> getPreferences(String userId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableUserPreferences,
        where: 'user_id = ?',
        whereArgs: [userId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return Map<String, dynamic>.from(rows.first);
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load preferences: $e');
    }
  }

  Future<void> upsertPreferences({
    required String userId,
    String? city,
    String? temperatureUnit,
    bool? demoFavSeeded,
    bool? useCurrentLocationWeather,
    String syncStatus = 'pending',
    String? updatedAt,
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      final existing = await getPreferences(userId);
      final row = <String, dynamic>{
        'id': existing?['id'] ?? userId,
        'user_id': userId,
        'city': city ?? (existing?['city'] as String?) ?? '',
        'temperature_unit': temperatureUnit ??
            (existing?['temperature_unit'] as String?) ??
            'C',
        'demo_fav_seeded': demoFavSeeded != null
            ? (demoFavSeeded ? 1 : 0)
            : (existing?['demo_fav_seeded'] as int?) ?? 0,
        'use_current_location_weather': useCurrentLocationWeather != null
            ? (useCurrentLocationWeather ? 1 : 0)
            : (existing?['use_current_location_weather'] as int?) ?? 0,
        'updated_at': updatedAt ?? DateTime.now().toUtc().toIso8601String(),
        'sync_status': syncStatus,
        'last_synced_at': lastSyncedAt ?? existing?['last_synced_at'],
      };
      await db.insert(
        tableUserPreferences,
        row,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to save preferences: $e');
    }
  }

  // ─── CLOTHING ITEMS CRUD ───────────────────────────────────────────────────

  Future<void> insertClothingItem(
    String userId,
    ClothingItem item, {
    String syncStatus = 'pending',
    String? remoteImagePath,
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      final existing = await getRawRowById(tableClothingItems, userId, item.id);
      final row = _clothingItemToRow(userId, item);
      row['sync_status'] = syncStatus;
      row['is_deleted'] = 0;
      row['remote_image_path'] = remoteImagePath ??
          (existing?['remote_image_path'] as String? ?? '');
      if (row['image_url'] == '' &&
          existing != null &&
          (existing['image_url'] as String? ?? '').isNotEmpty) {
        row['image_url'] = existing['image_url'];
      }
      row['last_synced_at'] = lastSyncedAt ?? existing?['last_synced_at'];
      await db.insert(
        tableClothingItems,
        row,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to insert clothing item: $e');
    }
  }

  Future<List<ClothingItem>> getClothingItemsByUser(String userId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableClothingItems,
        where: 'user_id = ? AND is_deleted = 0',
        whereArgs: [userId],
        orderBy: 'date_added DESC, rowid DESC',
      );
      return rows.map(_clothingItemFromRow).toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load clothing items: $e');
    }
  }

  Future<ClothingItem?> getClothingItemById(String userId, String id) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableClothingItems,
        where: 'user_id = ? AND id = ? AND is_deleted = 0',
        whereArgs: [userId, id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return _clothingItemFromRow(rows.first);
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load clothing item: $e');
    }
  }

  Future<void> updateClothingItem(
    String userId,
    ClothingItem item, {
    String syncStatus = 'pending',
    String? remoteImagePath,
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      final existing = await getRawRowById(tableClothingItems, userId, item.id);
      final row = _clothingItemToRow(userId, item);
      row['sync_status'] = syncStatus;
      row['is_deleted'] = 0;
      row['remote_image_path'] = remoteImagePath ??
          (existing?['remote_image_path'] as String? ?? '');
      if ((row['image_url'] as String).isEmpty &&
          existing != null &&
          (existing['image_url'] as String? ?? '').isNotEmpty) {
        row['image_url'] = existing['image_url'];
      }
      row['last_synced_at'] = lastSyncedAt ?? existing?['last_synced_at'];
      final count = await db.update(
        tableClothingItems,
        row,
        where: 'user_id = ? AND id = ?',
        whereArgs: [userId, item.id],
      );
      if (count == 0) {
        await db.insert(
          tableClothingItems,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to update clothing item: $e');
    }
  }

  Future<void> deleteClothingItem(String userId, String id) async {
    try {
      final db = await database;
      final existing = await getRawRowById(tableClothingItems, userId, id);
      if (existing == null) return;
      final wasSynced =
          (existing['last_synced_at'] as String? ?? '').isNotEmpty;
      if (wasSynced) {
        await db.update(
          tableClothingItems,
          {
            'is_deleted': 1,
            'sync_status': 'pending',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, id],
        );
      } else {
        await db.delete(
          tableClothingItems,
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, id],
        );
      }
      await db.delete(
        tableOutfitItems,
        where: 'user_id = ? AND clothing_item_id = ?',
        whereArgs: [userId, id],
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to delete clothing item: $e');
    }
  }

  Future<List<ClothingItem>> searchClothingItems(
    String userId,
    String query,
  ) async {
    try {
      final db = await database;
      final pattern = '%${query.trim().toLowerCase()}%';
      final rows = await db.query(
        tableClothingItems,
        where:
            'user_id = ? AND is_deleted = 0 AND (LOWER(name) LIKE ? OR LOWER(category) LIKE ? OR LOWER(subcategory) LIKE ? OR LOWER(primary_color) LIKE ? OR LOWER(season) LIKE ? OR LOWER(occasions) LIKE ? OR LOWER(notes) LIKE ?)',
        whereArgs: [
          userId,
          pattern,
          pattern,
          pattern,
          pattern,
          pattern,
          pattern,
          pattern,
        ],
        orderBy: 'date_added DESC, rowid DESC',
      );
      return rows.map(_clothingItemFromRow).toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to search clothing items: $e');
    }
  }

  Future<List<ClothingItem>> filterClothingItems(
    String userId, {
    String? category,
    String? color,
    String? season,
    String? occasion,
  }) async {
    try {
      final db = await database;
      final whereClauses = <String>['user_id = ?', 'is_deleted = 0'];
      final whereArgs = <Object?>[userId];

      if (category != null && category != 'All') {
        whereClauses.add('category = ?');
        whereArgs.add(category);
      }
      if (color != null && color.isNotEmpty) {
        whereClauses.add('LOWER(primary_color) LIKE ?');
        whereArgs.add('%${color.toLowerCase()}%');
      }
      if (season != null && season != 'All') {
        whereClauses.add('season = ?');
        whereArgs.add(season);
      }

      final rows = await db.query(
        tableClothingItems,
        where: whereClauses.join(' AND '),
        whereArgs: whereArgs,
        orderBy: 'date_added DESC, rowid DESC',
      );
      var items = rows.map(_clothingItemFromRow).toList();
      if (occasion != null && occasion.isNotEmpty) {
        items = items.where((i) => i.occasions.contains(occasion)).toList();
      }
      return items;
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to filter clothing items: $e');
    }
  }

  // ─── PLANNED OUTFITS CRUD ──────────────────────────────────────────────────

  Future<void> insertPlannedOutfit(
    String userId,
    PlannedOutfit plan, {
    String syncStatus = 'pending',
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final existing =
            await _getRawRowByIdTxn(txn, tablePlannedOutfits, userId, plan.id);
        final row = _plannedOutfitToRow(userId, plan);
        row['sync_status'] = syncStatus;
        row['is_deleted'] = 0;
        row['last_synced_at'] = lastSyncedAt ?? existing?['last_synced_at'];
        await txn.insert(
          tablePlannedOutfits,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await _replaceOutfitItemsTxn(
          txn,
          userId: userId,
          outfitId: plan.id,
          outfitType: 'planned',
          clothingItemIds: plan.clothingItemIds,
        );
      });
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to insert planned outfit: $e');
    }
  }

  Future<List<PlannedOutfit>> getPlannedOutfitsByUser(String userId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tablePlannedOutfits,
        where: 'user_id = ? AND is_deleted = 0',
        whereArgs: [userId],
        orderBy: 'planned_date ASC',
      );
      return rows.map(_plannedOutfitFromRow).toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load planned outfits: $e');
    }
  }

  Future<PlannedOutfit?> getPlannedOutfitById(String userId, String id) async {
    try {
      final db = await database;
      final rows = await db.query(
        tablePlannedOutfits,
        where: 'user_id = ? AND id = ? AND is_deleted = 0',
        whereArgs: [userId, id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return _plannedOutfitFromRow(rows.first);
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load planned outfit: $e');
    }
  }

  Future<void> updatePlannedOutfit(
    String userId,
    PlannedOutfit plan, {
    String syncStatus = 'pending',
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final existing =
            await _getRawRowByIdTxn(txn, tablePlannedOutfits, userId, plan.id);
        final row = _plannedOutfitToRow(userId, plan);
        row['sync_status'] = syncStatus;
        row['is_deleted'] = 0;
        row['last_synced_at'] = lastSyncedAt ?? existing?['last_synced_at'];
        final count = await txn.update(
          tablePlannedOutfits,
          row,
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, plan.id],
        );
        if (count == 0) {
          await txn.insert(
            tablePlannedOutfits,
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await _replaceOutfitItemsTxn(
          txn,
          userId: userId,
          outfitId: plan.id,
          outfitType: 'planned',
          clothingItemIds: plan.clothingItemIds,
        );
      });
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to update planned outfit: $e');
    }
  }

  Future<void> deletePlannedOutfit(String userId, String id) async {
    try {
      final db = await database;
      final existing = await getRawRowById(tablePlannedOutfits, userId, id);
      if (existing == null) return;
      final wasSynced =
          (existing['last_synced_at'] as String? ?? '').isNotEmpty;
      if (wasSynced) {
        await db.update(
          tablePlannedOutfits,
          {
            'is_deleted': 1,
            'sync_status': 'pending',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, id],
        );
      } else {
        await db.delete(
          tablePlannedOutfits,
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, id],
        );
      }
      await db.delete(
        tableOutfitItems,
        where: 'user_id = ? AND outfit_type = ? AND outfit_id = ?',
        whereArgs: [userId, 'planned', id],
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to delete planned outfit: $e');
    }
  }

  // ─── FAVORITES CRUD ────────────────────────────────────────────────────────

  static String deterministicFavoriteUuid(String userId, String outfitId) {
    return const Uuid().v5(Namespace.url.value, '$userId:$outfitId');
  }

  Future<void> addFavoriteOutfit(
    String userId,
    String outfitId, {
    bool isDemo = false,
    String syncStatus = 'pending',
    String? id,
    String? createdAt,
    String? updatedAt,
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final existingRows = await db.query(
        tableFavorites,
        where: 'user_id = ? AND outfit_id = ?',
        whereArgs: [userId, outfitId],
        limit: 1,
      );
      if (existingRows.isNotEmpty) {
        final existing = existingRows.first;
        await db.update(
          tableFavorites,
          {
            'is_demo': isDemo ? 1 : 0,
            'is_deleted': 0,
            'sync_status': syncStatus,
            'updated_at': updatedAt ?? nowIso,
            'last_synced_at': lastSyncedAt ?? existing['last_synced_at'],
          },
          where: 'id = ?',
          whereArgs: [existing['id']],
        );
        return;
      }
      final favId = id ?? deterministicFavoriteUuid(userId, outfitId);
      await db.insert(
        tableFavorites,
        {
          'id': favId,
          'user_id': userId,
          'outfit_id': outfitId,
          'is_demo': isDemo ? 1 : 0,
          'created_at': createdAt ?? nowIso,
          'updated_at': updatedAt ?? nowIso,
          'sync_status': syncStatus,
          'is_deleted': 0,
          'last_synced_at': lastSyncedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to add favorite outfit: $e');
    }
  }

  Future<void> removeFavoriteOutfit(String userId, String outfitId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableFavorites,
        where: 'user_id = ? AND outfit_id = ?',
        whereArgs: [userId, outfitId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final existing = rows.first;
      final wasSynced =
          (existing['last_synced_at'] as String? ?? '').isNotEmpty;
      if (wasSynced) {
        await db.update(
          tableFavorites,
          {
            'is_deleted': 1,
            'sync_status': 'pending',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [existing['id']],
        );
      } else {
        await db.delete(
          tableFavorites,
          where: 'user_id = ? AND outfit_id = ?',
          whereArgs: [userId, outfitId],
        );
      }
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to remove favorite outfit: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getFavoriteOutfits(String userId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableFavorites,
        where: 'user_id = ? AND is_deleted = 0',
        whereArgs: [userId],
        orderBy: 'rowid ASC',
      );
      return rows.map((r) => Map<String, dynamic>.from(r)).toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load favorite outfits: $e');
    }
  }

  Future<bool> isOutfitFavorite(String userId, String outfitId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableFavorites,
        columns: ['id'],
        where: 'user_id = ? AND outfit_id = ? AND is_deleted = 0',
        whereArgs: [userId, outfitId],
        limit: 1,
      );
      return rows.isNotEmpty;
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to check favorite outfit: $e');
    }
  }

  // ─── WARDROBE FAVORITES CRUD ───────────────────────────────────────────────

  Future<void> upsertWardrobeFavorite(
    SavedCombo combo, {
    String syncStatus = 'pending',
    String? lastSyncedAt,
  }) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final existing = await _getRawRowByIdTxn(
            txn, tableWardrobeFavorites, combo.userId, combo.id);
        final row = _savedComboToRow(combo);
        row['sync_status'] = syncStatus;
        row['is_deleted'] = 0;
        row['last_synced_at'] = lastSyncedAt ?? existing?['last_synced_at'];
        await txn.insert(
          tableWardrobeFavorites,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await _replaceOutfitItemsTxn(
          txn,
          userId: combo.userId,
          outfitId: row['id'] as String,
          outfitType: 'saved',
          clothingItemIds: combo.clothingItemIds,
        );
      });
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to save wardrobe favorite: $e');
    }
  }

  Future<List<SavedCombo>> getWardrobeFavorites(
    String userId, {
    bool? isFavorite,
  }) async {
    try {
      final db = await database;
      final where = StringBuffer('user_id = ? AND is_deleted = 0');
      final whereArgs = <Object?>[userId];
      if (isFavorite != null) {
        where.write(' AND is_favorite = ?');
        whereArgs.add(isFavorite ? 1 : 0);
      }
      final rows = await db.query(
        tableWardrobeFavorites,
        where: where.toString(),
        whereArgs: whereArgs,
        orderBy: 'created_at DESC, rowid DESC',
      );
      return rows.map(_savedComboFromRow).toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load wardrobe favorites: $e');
    }
  }

  Future<void> setWardrobeFavoriteArchived(
    String userId,
    String id, {
    required bool archived,
  }) async {
    try {
      final db = await database;
      final updated = await db.update(
        tableWardrobeFavorites,
        {
          'is_favorite': archived ? 0 : 1,
          'sync_status': 'pending',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'user_id = ? AND id = ? AND is_deleted = 0',
        whereArgs: [userId, id],
      );
      if (updated == 0) {
        throw DatabaseExceptionWrapper('Wardrobe combination not found: $id');
      }
    } catch (e) {
      if (e is DatabaseExceptionWrapper) rethrow;
      throw DatabaseExceptionWrapper('Failed to archive wardrobe favorite: $e');
    }
  }

  Future<void> deleteWardrobeFavorite(String userId, String id) async {
    try {
      final db = await database;
      final existing = await getRawRowById(tableWardrobeFavorites, userId, id);
      if (existing == null || ((existing['is_deleted'] as num?)?.toInt() ?? 0) == 1) {
        throw DatabaseExceptionWrapper('Wardrobe combination not found: $id');
      }
      final wasSynced =
          (existing['last_synced_at'] as String? ?? '').isNotEmpty;
      if (wasSynced) {
        await db.update(
          tableWardrobeFavorites,
          {
            'is_deleted': 1,
            'sync_status': 'pending',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, id],
        );
      } else {
        await db.delete(
          tableWardrobeFavorites,
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, id],
        );
      }
      await db.delete(
        tableOutfitItems,
        where: 'user_id = ? AND outfit_type = ? AND outfit_id = ?',
        whereArgs: [userId, 'saved', id],
      );
    } catch (e) {
      if (e is DatabaseExceptionWrapper) rethrow;
      throw DatabaseExceptionWrapper('Failed to delete wardrobe favorite: $e');
    }
  }

  // ─── WEAR HISTORY CRUD ─────────────────────────────────────────────────────

  Future<void> insertWearRecord(
    WearRecord record, {
    String syncStatus = 'pending',
    String? lastSyncedAt,
    bool incrementClothingWearCount = true,
  }) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final nowIso = DateTime.now().toUtc().toIso8601String();
        final row = _wearRecordToRow(record);
        row['updated_at'] = nowIso;
        row['sync_status'] = syncStatus;
        row['is_deleted'] = 0;
        if (lastSyncedAt != null) {
          row['last_synced_at'] = lastSyncedAt;
        }
        await txn.insert(
          tableWearHistory,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        if (incrementClothingWearCount &&
            record.source == 'wardrobe' &&
            record.sourceId.isNotEmpty) {
          await txn.rawUpdate(
            '''
            UPDATE $tableClothingItems
            SET wear_count = wear_count + 1,
                last_worn = ?,
                updated_at = ?,
                sync_status = 'pending'
            WHERE user_id = ? AND id = ? AND is_demo = 0 AND is_deleted = 0
            ''',
            [
              record.wornAt.toIso8601String(),
              nowIso,
              record.userId,
              record.sourceId,
            ],
          );
        }
      });
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to insert wear record: $e');
    }
  }

  Future<List<WearRecord>> getWearHistory(String userId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableWearHistory,
        where: 'user_id = ? AND is_deleted = 0',
        whereArgs: [userId],
        orderBy: 'worn_at DESC, rowid DESC',
      );
      return rows.map(_wearRecordFromRow).toList();
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to load wear history: $e');
    }
  }

  Future<int> wearCountFor(String userId, String sourceId) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM $tableWearHistory WHERE user_id = ? AND source_id = ? AND is_deleted = 0',
        [userId, sourceId],
      );
      if (result.isEmpty) return 0;
      return (result.first['cnt'] as num?)?.toInt() ?? 0;
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to count wear history: $e');
    }
  }

  Future<DateTime?> lastWornFor(String userId, String sourceId) async {
    try {
      final db = await database;
      final rows = await db.query(
        tableWearHistory,
        columns: ['worn_at'],
        where: 'user_id = ? AND source_id = ? AND is_deleted = 0',
        whereArgs: [userId, sourceId],
        orderBy: 'worn_at DESC, rowid DESC',
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return DateTime.tryParse(rows.first['worn_at'] as String? ?? '');
    } catch (e) {
      throw DatabaseExceptionWrapper('Failed to get last worn date: $e');
    }
  }

  // ─── OUTFIT ITEMS JUNCTION HELPERS ─────────────────────────────────────────

  Future<void> _replaceOutfitItemsTxn(
    DatabaseExecutor txn, {
    required String userId,
    required String outfitId,
    required String outfitType,
    required List<String> clothingItemIds,
  }) async {
    await txn.delete(
      tableOutfitItems,
      where: 'user_id = ? AND outfit_type = ? AND outfit_id = ?',
      whereArgs: [userId, outfitType, outfitId],
    );
    final nowIso = DateTime.now().toUtc().toIso8601String();
    for (final itemId in clothingItemIds.toSet()) {
      if (itemId.trim().isEmpty) continue;
      await txn.insert(tableOutfitItems, {
        'id': const Uuid().v4(),
        'user_id': userId,
        'outfit_id': outfitId,
        'outfit_type': outfitType,
        'clothing_item_id': itemId.trim(),
        'created_at': nowIso,
      });
    }
  }

  Future<List<String>> getClothingIdsForOutfit(
    String userId,
    String outfitType,
    String outfitId,
  ) async {
    final db = await database;
    final rows = await db.query(
      tableOutfitItems,
      columns: ['clothing_item_id'],
      where: 'user_id = ? AND outfit_type = ? AND outfit_id = ?',
      whereArgs: [userId, outfitType, outfitId],
    );
    return rows.map((r) => r['clothing_item_id'] as String).toList();
  }

  // ─── SYNC HELPERS ──────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> _getRawRowByIdTxn(
    DatabaseExecutor txn,
    String table,
    String userId,
    String id,
  ) async {
    final rows = await txn.query(
      table,
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }

  Future<Map<String, dynamic>?> getRawRowById(
    String table,
    String userId,
    String id,
  ) async {
    final db = await database;
    return _getRawRowByIdTxn(db, table, userId, id);
  }

  Future<List<Map<String, dynamic>>> getPendingSyncRows(
    String table,
    String userId,
  ) async {
    final db = await database;
    final rows = await db.query(
      table,
      where: "user_id = ? AND sync_status IN ('pending', 'failed')",
      whereArgs: [userId],
    );
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<int> getPendingSyncCount(String userId) async {
    final db = await database;
    var total = 0;
    for (final table in [
      tableUserProfiles,
      tableUserPreferences,
      tableClothingItems,
      tableFavorites,
      tableWardrobeFavorites,
      tablePlannedOutfits,
      tableWearHistory,
    ]) {
      final res = await db.rawQuery(
        "SELECT COUNT(*) AS cnt FROM $table WHERE user_id = ? AND sync_status IN ('pending', 'failed')",
        [userId],
      );
      total += (res.first['cnt'] as num?)?.toInt() ?? 0;
    }
    return total;
  }

  Future<void> markRowSynced(
    String table,
    String userId,
    String id, {
    String? syncedAt,
    Map<String, Object?> extra = const {},
  }) async {
    final db = await database;
    final nowIso = syncedAt ?? DateTime.now().toUtc().toIso8601String();
    final values = <String, Object?>{
      'sync_status': 'synced',
      'last_synced_at': nowIso,
      ...extra,
    };
    await db.update(
      table,
      values,
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, id],
    );
  }

  Future<void> markRowSyncFailed(
    String table,
    String userId,
    String id,
  ) async {
    final db = await database;
    await db.update(
      table,
      {'sync_status': 'failed'},
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, id],
    );
  }

  Future<void> hardDeleteRow(String table, String userId, String id) async {
    final db = await database;
    await db.delete(
      table,
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, id],
    );
  }

  // ─── ROW MAPPERS ───────────────────────────────────────────────────────────

  Map<String, dynamic> _userToRow(UserAccount user) => {
        'id': user.id,
        'full_name': user.fullName,
        'email': user.email,
        'password_hash': user.passwordHash,
        'salt': user.salt,
        'created_at': user.createdAt.toIso8601String(),
      };

  UserAccount _userFromRow(Map<String, dynamic> row) => UserAccount(
        id: row['id'] as String,
        fullName: row['full_name'] as String? ?? '',
        email: row['email'] as String,
        passwordHash: row['password_hash'] as String,
        salt: row['salt'] as String,
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> _profileToRow(UserProfile profile) => {
        'id': profile.userId,
        'user_id': profile.userId,
        'full_name': profile.fullName,
        'email': profile.email,
        'city': profile.city,
        'preferred_style': profile.preferredStyle,
        'favorite_colors': jsonEncode(profile.favoriteColors),
        'photo_path': profile.photoPath,
        'updated_at': profile.updatedAt.toUtc().toIso8601String(),
      };

  UserProfile _profileFromRow(Map<String, dynamic> row) {
    final rawColors = row['favorite_colors'] as String? ?? '[]';
    List<String> colors = [];
    if (rawColors.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawColors);
        if (decoded is List) {
          colors = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        colors = rawColors
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    }
    final localPhoto = row['photo_path'] as String? ?? '';
    final remotePhoto = row['remote_photo_path'] as String? ?? '';
    return UserProfile(
      userId: row['user_id'] as String,
      fullName: row['full_name'] as String? ?? '',
      email: row['email'] as String? ?? '',
      city: row['city'] as String? ?? '',
      preferredStyle: row['preferred_style'] as String? ?? 'Eastern',
      favoriteColors: colors,
      photoPath: localPhoto.isNotEmpty ? localPhoto : remotePhoto,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> _clothingItemToRow(String userId, ClothingItem item) => {
        'id': item.id,
        'user_id': userId,
        'name': item.name,
        'category': item.category,
        'category_id': item.categoryId,
        'subcategory': item.subcategory,
        'primary_color': item.primaryColor,
        'secondary_color': item.secondaryColor,
        'season': item.season,
        'occasions': item.occasions.join(','),
        'notes': item.notes,
        'image_path': item.imagePath,
        'image_url': item.imageUrl,
        'date_added': item.dateAdded.toIso8601String(),
        'updated_at': item.updatedAt.toUtc().toIso8601String(),
        'is_demo': item.isDemo ? 1 : 0,
        'wear_count': item.wearCount,
        'last_worn': item.lastWorn?.toIso8601String(),
      };

  ClothingItem _clothingItemFromRow(Map<String, dynamic> row) {
    final rawOccasions = (row['occasions'] as String?) ?? '';
    final localImage = (row['image_path'] as String?) ?? '';
    final remoteImage = (row['remote_image_path'] as String?) ?? '';
    final imageUrl = (row['image_url'] as String?) ?? '';
    final resolvedImage = localImage.isNotEmpty
        ? localImage
        : (remoteImage.isNotEmpty ? remoteImage : imageUrl);
    final category = row['category'] as String;
    final rawCategoryId = row['category_id'] as String?;
    return ClothingItem(
      id: row['id'] as String,
      name: row['name'] as String,
      category: category,
      categoryId: (rawCategoryId != null && rawCategoryId.isNotEmpty)
          ? rawCategoryId
          : ClothingItem.categoryIdFor(category),
      subcategory: (row['subcategory'] as String?) ?? '',
      primaryColor: row['primary_color'] as String,
      secondaryColor: (row['secondary_color'] as String?) ?? '',
      season: (row['season'] as String?) ?? 'All',
      occasions: rawOccasions.isEmpty ? [] : rawOccasions.split(','),
      notes: (row['notes'] as String?) ?? '',
      imagePath: resolvedImage,
      imageUrl: imageUrl.isNotEmpty ? imageUrl : remoteImage,
      dateAdded: DateTime.tryParse(row['date_added'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      syncStatus: (row['sync_status'] as String?) ?? 'pending',
      isDemo: (row['is_demo'] as num?)?.toInt() == 1,
      wearCount: (row['wear_count'] as num?)?.toInt() ?? 0,
      lastWorn: row['last_worn'] == null || (row['last_worn'] as String).isEmpty
          ? null
          : DateTime.tryParse(row['last_worn'] as String),
    );
  }

  Map<String, dynamic> _plannedOutfitToRow(String userId, PlannedOutfit plan) =>
      {
        'id': plan.id,
        'user_id': userId,
        'planned_date': plan.plannedDate.toIso8601String(),
        'occasion': plan.occasion,
        'season': plan.season,
        'clothing_item_ids': plan.clothingItemIds.join(','),
        'catalog_outfit_id': plan.catalogOutfitId,
        'notes': plan.notes,
        'reminder_enabled': plan.reminderEnabled ? 1 : 0,
        'reminder_time': plan.reminderTime,
        'updated_at': plan.updatedAt.toUtc().toIso8601String(),
      };

  PlannedOutfit _plannedOutfitFromRow(Map<String, dynamic> row) {
    final rawIds = (row['clothing_item_ids'] as String?) ?? '';
    return PlannedOutfit(
      id: row['id'] as String,
      plannedDate: DateTime.parse(row['planned_date'] as String),
      occasion: row['occasion'] as String,
      season: (row['season'] as String?) ?? 'All',
      clothingItemIds: rawIds.isEmpty ? [] : rawIds.split(','),
      catalogOutfitId: (row['catalog_outfit_id'] as String?) ?? '',
      notes: (row['notes'] as String?) ?? '',
      reminderEnabled: ((row['reminder_enabled'] as num?)?.toInt() ?? 0) == 1,
      reminderTime: (row['reminder_time'] as String?) ?? '08:00',
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> _savedComboToRow(SavedCombo combo) => {
        'id': combo.id.isEmpty ? const Uuid().v4() : combo.id,
        'user_id': combo.userId,
        'name': combo.name,
        'occasion': combo.occasion,
        'season': combo.season,
        'clothing_item_ids': combo.clothingItemIds.join(','),
        'image_paths': jsonEncode(combo.imagePaths),
        'notes': combo.notes,
        'is_favorite': combo.isFavorite ? 1 : 0,
        'created_at': combo.createdAt.toIso8601String(),
        'updated_at': combo.updatedAt.toUtc().toIso8601String(),
      };

  SavedCombo _savedComboFromRow(Map<String, dynamic> row) {
    final rawIds = (row['clothing_item_ids'] as String?) ?? '';
    final rawImages = (row['image_paths'] as String?) ?? '[]';
    List<String> images = [];
    if (rawImages.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawImages);
        if (decoded is List) {
          images = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        images = rawImages
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    }
    return SavedCombo(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      name: row['name'] as String? ?? 'My Combination',
      occasion: row['occasion'] as String? ?? '',
      season: row['season'] as String? ?? 'All',
      clothingItemIds: rawIds.isEmpty ? [] : rawIds.split(','),
      imagePaths: images,
      notes: row['notes'] as String? ?? '',
      isFavorite: ((row['is_favorite'] as num?)?.toInt() ?? 0) == 1,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> _wearRecordToRow(WearRecord record) => {
        'id': record.id,
        'user_id': record.userId,
        'title': record.title,
        'image_path': record.imagePath,
        'source': record.source,
        'source_id': record.sourceId,
        'worn_at': record.wornAt.toIso8601String(),
      };

  WearRecord _wearRecordFromRow(Map<String, dynamic> row) => WearRecord(
        id: row['id'] as String,
        userId: row['user_id'] as String,
        title: row['title'] as String? ?? 'Outfit',
        imagePath: row['image_path'] as String? ?? '',
        source: row['source'] as String? ?? 'catalog',
        sourceId: row['source_id'] as String? ?? '',
        wornAt: DateTime.tryParse(row['worn_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

class DatabaseExceptionWrapper implements Exception {
  final String message;
  DatabaseExceptionWrapper(this.message);

  @override
  String toString() => message;
}
