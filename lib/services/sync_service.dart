import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/clothing_item.dart';
import '../models/planned_outfit.dart';
import '../models/user_account.dart';
import 'database_helper.dart';
import 'supabase_service.dart';
import 'supabase_storage_service.dart';

enum SyncStatus { idle, syncing, synced, offline, error }

class SyncState {
  final SyncStatus status;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  const SyncState({
    this.status = SyncStatus.idle,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  SyncState copyWith({
    SyncStatus? status,
    int? pendingCount,
    DateTime? lastSyncedAt,
    String? lastError,
  }) {
    return SyncState(
      status: status ?? this.status,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: lastError,
    );
  }
}

class SyncResult {
  final bool success;
  final int pushedCount;
  final int pulledCount;
  final int pendingRemaining;
  final String? error;

  const SyncResult({
    required this.success,
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.pendingRemaining = 0,
    this.error,
  });
}

/// Remote persistence abstraction used by [SyncService] (backed by Supabase
/// in production and replaceable in automated tests).
abstract class SyncRemoteGateway {
  String? get authenticatedUserId;

  Future<void> upsertRow(
    String table,
    Map<String, dynamic> data, {
    String? onConflict,
  });

  Future<List<Map<String, dynamic>>> fetchRows(String table, String userId);

  Future<void> replaceOutfitItems({
    required String userId,
    required String outfitId,
    required String outfitType,
    required List<String> clothingItemIds,
  });

  Future<String?> uploadClothingImage({
    required String userId,
    required String itemId,
    required String localPath,
  });

  Future<String?> uploadProfilePhoto({
    required String userId,
    required String localPath,
  });

  Future<void> deleteRemoteImage(String path);
}

class SupabaseSyncGateway implements SyncRemoteGateway {
  final SupabaseStorageService _storage = SupabaseStorageService();

  @override
  String? get authenticatedUserId =>
      SupabaseService.client?.auth.currentUser?.id;

  @override
  Future<void> upsertRow(
    String table,
    Map<String, dynamic> data, {
    String? onConflict,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Supabase user is not authenticated.');
    }
    if (onConflict != null && onConflict.isNotEmpty) {
      await client.from(table).upsert(data, onConflict: onConflict);
    } else {
      await client.from(table).upsert(data);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchRows(
    String table,
    String userId,
  ) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Supabase user is not authenticated.');
    }
    final rows = await client.from(table).select().eq('user_id', userId);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  @override
  Future<void> replaceOutfitItems({
    required String userId,
    required String outfitId,
    required String outfitType,
    required List<String> clothingItemIds,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Supabase user is not authenticated.');
    }
    final column =
        outfitType == 'planned' ? 'planned_outfit_id' : 'saved_outfit_id';
    await client
        .from('outfit_items')
        .delete()
        .eq('user_id', userId)
        .eq(column, outfitId);

    final validIds = clothingItemIds.where((id) => id.trim().isNotEmpty).toSet();
    if (validIds.isEmpty) return;

    final rows = validIds
        .map((itemId) => <String, dynamic>{
              'user_id': userId,
              column: outfitId,
              'clothing_item_id': itemId,
            })
        .toList();
    await client.from('outfit_items').insert(rows);
  }

  @override
  Future<String?> uploadClothingImage({
    required String userId,
    required String itemId,
    required String localPath,
  }) {
    return _storage.uploadClothingImage(
      userId: userId,
      itemId: itemId,
      localPath: localPath,
    );
  }

  @override
  Future<String?> uploadProfilePhoto({
    required String userId,
    required String localPath,
  }) {
    return _storage.uploadProfilePhoto(userId: userId, localPath: localPath);
  }

  @override
  Future<void> deleteRemoteImage(String path) {
    return _storage.deleteRemoteImage(path);
  }
}

/// Bidirectional offline-first synchronization coordinator between SQLite and
/// Supabase PostgreSQL + Storage.
class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final DatabaseHelper _db = DatabaseHelper();
  SyncRemoteGateway _gateway = SupabaseSyncGateway();

  final ValueNotifier<SyncState> state = ValueNotifier(const SyncState());

  Future<SyncResult>? _activeSync;
  DateTime? _lastSyncAttempt;

  @visibleForTesting
  void setGatewayForTesting(SyncRemoteGateway? gateway) {
    _gateway = gateway ?? SupabaseSyncGateway();
  }

  Future<int> pendingCount(String userId) => _db.getPendingSyncCount(userId);

  /// Runs a sync if more than [minInterval] has elapsed since the previous one.
  Future<SyncResult> syncIfDue({
    Duration minInterval = const Duration(seconds: 8),
  }) async {
    final now = DateTime.now();
    if (_lastSyncAttempt != null &&
        now.difference(_lastSyncAttempt!) < minInterval) {
      final uid = _gateway.authenticatedUserId;
      final remaining = uid == null ? 0 : await _db.getPendingSyncCount(uid);
      return SyncResult(success: true, pendingRemaining: remaining);
    }
    return syncAll();
  }

  /// Synchronizes all pending local changes to Supabase and pulls remote updates.
  Future<SyncResult> syncAll({String? userId}) {
    if (_activeSync != null) return _activeSync!;
    final future = _runSync(userId: userId).whenComplete(() {
      _activeSync = null;
    });
    _activeSync = future;
    return future;
  }

  Future<SyncResult> _runSync({String? userId}) async {
    _lastSyncAttempt = DateTime.now();
    final authedUid = _gateway.authenticatedUserId;
    final uid = (authedUid != null && authedUid.isNotEmpty)
        ? authedUid
        : userId;
    if (authedUid == null || authedUid.isEmpty || uid == null || uid.isEmpty) {
      final remaining =
          (uid != null && uid.isNotEmpty) ? await _db.getPendingSyncCount(uid) : 0;
      state.value = state.value.copyWith(
        status: SyncStatus.offline,
        pendingCount: remaining,
      );
      return SyncResult(
        success: false,
        pendingRemaining: remaining,
        error: 'Not authenticated.',
      );
    }

    state.value = state.value.copyWith(
      status: SyncStatus.syncing,
      lastError: null,
    );

    var pushed = 0;
    var pulled = 0;
    String? firstError;

    try {
      // ─── PHASE 1: PUSH LOCAL PENDING CHANGES ──────────────────────────────
      pushed += await _pushProfiles(uid);
      pushed += await _pushPreferences(uid);
      pushed += await _pushClothingItems(uid);
      pushed += await _pushFavorites(uid);
      pushed += await _pushSavedOutfits(uid);
      pushed += await _pushPlannedOutfits(uid);
      pushed += await _pushWearHistory(uid);

      // ─── PHASE 2: PULL REMOTE UPDATES ─────────────────────────────────────
      pulled += await _pullProfiles(uid);
      pulled += await _pullPreferences(uid);
      pulled += await _pullClothingItems(uid);
      pulled += await _pullFavorites(uid);
      pulled += await _pullSavedOutfits(uid);
      pulled += await _pullPlannedOutfits(uid);
      pulled += await _pullWearHistory(uid);
    } catch (error) {
      firstError = error.toString();
      debugPrint('Sync warning: $error');
    }

    final remaining = await _db.getPendingSyncCount(uid);
    final now = DateTime.now().toUtc();
    if (firstError == null && remaining == 0) {
      state.value = SyncState(
        status: SyncStatus.synced,
        pendingCount: 0,
        lastSyncedAt: now,
      );
      return SyncResult(
        success: true,
        pushedCount: pushed,
        pulledCount: pulled,
        pendingRemaining: 0,
      );
    }

    state.value = SyncState(
      status: firstError != null ? SyncStatus.error : SyncStatus.offline,
      pendingCount: remaining,
      lastSyncedAt: state.value.lastSyncedAt,
      lastError: firstError,
    );
    return SyncResult(
      success: firstError == null,
      pushedCount: pushed,
      pulledCount: pulled,
      pendingRemaining: remaining,
      error: firstError,
    );
  }

  // ─── PUSH IMPLEMENTATIONS ──────────────────────────────────────────────────

  Future<int> _pushProfiles(String uid) async {
    final rows =
        await _db.getPendingSyncRows(DatabaseHelper.tableUserProfiles, uid);
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      try {
        var remotePhoto = row['remote_photo_path'] as String? ?? '';
        final localPhoto = row['photo_path'] as String? ?? '';
        if (SupabaseStorageService.isLocalUploadable(localPhoto)) {
          final uploaded = await _gateway.uploadProfilePhoto(
            userId: uid,
            localPath: localPhoto,
          );
          if (uploaded != null && uploaded.isNotEmpty) {
            remotePhoto = uploaded;
          }
        } else if (SupabaseStorageService.isRemoteStorageRef(localPhoto)) {
          remotePhoto = localPhoto;
        } else if (localPhoto.isEmpty && remotePhoto.isNotEmpty) {
          await _gateway.deleteRemoteImage(remotePhoto);
          remotePhoto = '';
        }

        final favoriteColors = _decodeJsonStringList(row['favorite_colors']);
        final updatedAt = _isoOrNow(row['updated_at'] as String?);
        await _gateway.upsertRow(
          'profiles',
          {
            'user_id': uid,
            'full_name': row['full_name'] ?? '',
            'email': row['email'] ?? '',
            'city': row['city'] ?? '',
            'preferred_style': row['preferred_style'] ?? 'Eastern',
            'favorite_colors': favoriteColors,
            'photo_path': remotePhoto,
            'updated_at': updatedAt,
          },
          onConflict: 'user_id',
        );
        await _db.markRowSynced(
          DatabaseHelper.tableUserProfiles,
          uid,
          id,
          extra: {'remote_photo_path': remotePhoto},
        );
        count++;
      } catch (_) {
        await _db.markRowSyncFailed(DatabaseHelper.tableUserProfiles, uid, id);
        rethrow;
      }
    }
    return count;
  }

  Future<int> _pushPreferences(String uid) async {
    final rows =
        await _db.getPendingSyncRows(DatabaseHelper.tableUserPreferences, uid);
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      try {
        await _gateway.upsertRow(
          'user_preferences',
          {
            'user_id': uid,
            'city': row['city'] ?? '',
            'temperature_unit': row['temperature_unit'] ?? 'C',
            'use_current_location_weather':
                ((row['use_current_location_weather'] as num?)?.toInt() ?? 0) ==
                    1,
            'updated_at': _isoOrNow(row['updated_at'] as String?),
          },
          onConflict: 'user_id',
        );
        await _db.markRowSynced(DatabaseHelper.tableUserPreferences, uid, id);
        count++;
      } catch (_) {
        await _db.markRowSyncFailed(
            DatabaseHelper.tableUserPreferences, uid, id);
        rethrow;
      }
    }
    return count;
  }

  Future<int> _pushClothingItems(String uid) async {
    final rows =
        await _db.getPendingSyncRows(DatabaseHelper.tableClothingItems, uid);
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final isDeleted = ((row['is_deleted'] as num?)?.toInt() ?? 0) == 1;
      try {
        var remoteImagePath = row['remote_image_path'] as String? ?? '';
        final localImagePath = row['image_path'] as String? ?? '';
        final updatedAt = _isoOrNow(row['updated_at'] as String?);

        if (isDeleted) {
          if (remoteImagePath.isNotEmpty) {
            try {
              await _gateway.deleteRemoteImage(remoteImagePath);
            } catch (_) {}
          }
          await _gateway.upsertRow(
            'clothing_items',
            {
              'id': id,
              'user_id': uid,
              'name': row['name'] ?? '',
              'category': row['category'] ?? '',
              'primary_color': row['primary_color'] ?? '',
              'updated_at': updatedAt,
              'deleted_at': updatedAt,
            },
            onConflict: 'id',
          );
          await _db.hardDeleteRow(DatabaseHelper.tableClothingItems, uid, id);
          count++;
          continue;
        }

        if (SupabaseStorageService.isLocalUploadable(localImagePath)) {
          final uploaded = await _gateway.uploadClothingImage(
            userId: uid,
            itemId: id,
            localPath: localImagePath,
          );
          if (uploaded != null && uploaded.isNotEmpty) {
            remoteImagePath = uploaded;
          }
        } else if (SupabaseStorageService.isRemoteStorageRef(localImagePath)) {
          remoteImagePath = localImagePath;
        } else if (localImagePath.isEmpty && remoteImagePath.isNotEmpty) {
          try {
            await _gateway.deleteRemoteImage(remoteImagePath);
          } catch (_) {}
          remoteImagePath = '';
        }

        final remoteUrlOrAsset = remoteImagePath.isNotEmpty
            ? remoteImagePath
            : (localImagePath.startsWith('assets/') ||
                    localImagePath.startsWith('http')
                ? localImagePath
                : '');

        final rawOccasions = (row['occasions'] as String?) ?? '';
        final occasions = rawOccasions
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        await _gateway.upsertRow(
          'clothing_items',
          {
            'id': id,
            'user_id': uid,
            'name': row['name'],
            'category': row['category'],
            'category_id': (row['category_id'] as String?)?.isNotEmpty == true
                ? row['category_id']
                : ClothingItem.categoryIdFor(row['category'] as String? ?? ''),
            'subcategory': row['subcategory'] ?? '',
            'primary_color': row['primary_color'],
            'secondary_color': row['secondary_color'] ?? '',
            'season': row['season'] ?? 'All',
            'occasions': occasions,
            'notes': row['notes'] ?? '',
            'image_path': remoteUrlOrAsset,
            'image_url': remoteUrlOrAsset,
            'date_added': _isoOrNow(row['date_added'] as String?),
            'is_demo': ((row['is_demo'] as num?)?.toInt() ?? 0) == 1,
            'wear_count': (row['wear_count'] as num?)?.toInt() ?? 0,
            'last_worn': (row['last_worn'] as String?)?.isNotEmpty == true
                ? row['last_worn']
                : null,
            'updated_at': updatedAt,
            'deleted_at': null,
          },
          onConflict: 'id',
        );

        await _db.markRowSynced(
          DatabaseHelper.tableClothingItems,
          uid,
          id,
          extra: {
            'remote_image_path': remoteImagePath,
            'image_url': remoteUrlOrAsset,
          },
        );
        count++;
      } catch (_) {
        await _db.markRowSyncFailed(DatabaseHelper.tableClothingItems, uid, id);
        rethrow;
      }
    }
    return count;
  }

  Future<int> _pushFavorites(String uid) async {
    final rows =
        await _db.getPendingSyncRows(DatabaseHelper.tableFavorites, uid);
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final isDeleted = ((row['is_deleted'] as num?)?.toInt() ?? 0) == 1;
      try {
        final updatedAt = _isoOrNow(row['updated_at'] as String?);
        if (isDeleted) {
          await _gateway.upsertRow(
            'favorites',
            {
              'id': id,
              'user_id': uid,
              'outfit_id': row['outfit_id'],
              'is_demo': ((row['is_demo'] as num?)?.toInt() ?? 0) == 1,
              'updated_at': updatedAt,
              'deleted_at': updatedAt,
            },
            onConflict: 'user_id,outfit_id',
          );
          await _db.hardDeleteRow(DatabaseHelper.tableFavorites, uid, id);
        } else {
          await _gateway.upsertRow(
            'favorites',
            {
              'id': id,
              'user_id': uid,
              'outfit_id': row['outfit_id'],
              'is_demo': ((row['is_demo'] as num?)?.toInt() ?? 0) == 1,
              'created_at': _isoOrNow(row['created_at'] as String?),
              'updated_at': updatedAt,
              'deleted_at': null,
            },
            onConflict: 'user_id,outfit_id',
          );
          await _db.markRowSynced(DatabaseHelper.tableFavorites, uid, id);
        }
        count++;
      } catch (_) {
        await _db.markRowSyncFailed(DatabaseHelper.tableFavorites, uid, id);
        rethrow;
      }
    }
    return count;
  }

  Future<int> _pushSavedOutfits(String uid) async {
    final rows = await _db.getPendingSyncRows(
        DatabaseHelper.tableWardrobeFavorites, uid);
    var count = 0;
    final activeClothingIds =
        (await _db.getClothingItemsByUser(uid)).map((c) => c.id).toSet();

    for (final row in rows) {
      final id = row['id'] as String;
      final isDeleted = ((row['is_deleted'] as num?)?.toInt() ?? 0) == 1;
      try {
        final updatedAt = _isoOrNow(row['updated_at'] as String?);
        final rawIds = (row['clothing_item_ids'] as String?) ?? '';
        final itemIds = rawIds
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        if (isDeleted) {
          await _gateway.upsertRow(
            'saved_outfits',
            {
              'id': id,
              'user_id': uid,
              'name': row['name'] ?? 'My Combination',
              'updated_at': updatedAt,
              'deleted_at': updatedAt,
            },
            onConflict: 'id',
          );
          await _db.hardDeleteRow(
              DatabaseHelper.tableWardrobeFavorites, uid, id);
        } else {
          final imagePaths = _decodeJsonStringList(row['image_paths']);
          await _gateway.upsertRow(
            'saved_outfits',
            {
              'id': id,
              'user_id': uid,
              'name': row['name'] ?? 'My Combination',
              'occasion': row['occasion'] ?? '',
              'season': row['season'] ?? 'All',
              'clothing_item_ids': itemIds,
              'image_paths': imagePaths,
              'notes': row['notes'] ?? '',
              'is_favorite':
                  ((row['is_favorite'] as num?)?.toInt() ?? 0) == 1,
              'created_at': _isoOrNow(row['created_at'] as String?),
              'updated_at': updatedAt,
              'deleted_at': null,
            },
            onConflict: 'id',
          );
          final validItemIds = itemIds
              .where((cid) => activeClothingIds.contains(cid))
              .toList();
          await _gateway.replaceOutfitItems(
            userId: uid,
            outfitId: id,
            outfitType: 'saved',
            clothingItemIds: validItemIds,
          );
          await _db.markRowSynced(
              DatabaseHelper.tableWardrobeFavorites, uid, id);
        }
        count++;
      } catch (_) {
        await _db.markRowSyncFailed(
            DatabaseHelper.tableWardrobeFavorites, uid, id);
        rethrow;
      }
    }
    return count;
  }

  Future<int> _pushPlannedOutfits(String uid) async {
    final rows =
        await _db.getPendingSyncRows(DatabaseHelper.tablePlannedOutfits, uid);
    var count = 0;
    final activeClothingIds =
        (await _db.getClothingItemsByUser(uid)).map((c) => c.id).toSet();

    for (final row in rows) {
      final id = row['id'] as String;
      final isDeleted = ((row['is_deleted'] as num?)?.toInt() ?? 0) == 1;
      try {
        final updatedAt = _isoOrNow(row['updated_at'] as String?);
        final rawIds = (row['clothing_item_ids'] as String?) ?? '';
        final itemIds = rawIds
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        if (isDeleted) {
          await _gateway.upsertRow(
            'planned_outfits',
            {
              'id': id,
              'user_id': uid,
              'planned_date': row['planned_date'],
              'occasion': row['occasion'] ?? 'Casual',
              'updated_at': updatedAt,
              'deleted_at': updatedAt,
            },
            onConflict: 'id',
          );
          await _db.hardDeleteRow(DatabaseHelper.tablePlannedOutfits, uid, id);
        } else {
          await _gateway.upsertRow(
            'planned_outfits',
            {
              'id': id,
              'user_id': uid,
              'planned_date': row['planned_date'],
              'occasion': row['occasion'] ?? 'Casual',
              'season': row['season'] ?? 'All',
              'clothing_item_ids': itemIds,
              'catalog_outfit_id': row['catalog_outfit_id'] ?? '',
              'notes': row['notes'] ?? '',
              'reminder_enabled':
                  ((row['reminder_enabled'] as num?)?.toInt() ?? 0) == 1,
              'reminder_time': row['reminder_time'] ?? '08:00',
              'updated_at': updatedAt,
              'deleted_at': null,
            },
            onConflict: 'id',
          );
          final validItemIds = itemIds
              .where((cid) => activeClothingIds.contains(cid))
              .toList();
          await _gateway.replaceOutfitItems(
            userId: uid,
            outfitId: id,
            outfitType: 'planned',
            clothingItemIds: validItemIds,
          );
          await _db.markRowSynced(
              DatabaseHelper.tablePlannedOutfits, uid, id);
        }
        count++;
      } catch (_) {
        await _db.markRowSyncFailed(
            DatabaseHelper.tablePlannedOutfits, uid, id);
        rethrow;
      }
    }
    return count;
  }

  Future<int> _pushWearHistory(String uid) async {
    final rows =
        await _db.getPendingSyncRows(DatabaseHelper.tableWearHistory, uid);
    var count = 0;
    final activeClothingIds =
        (await _db.getClothingItemsByUser(uid)).map((c) => c.id).toSet();

    for (final row in rows) {
      final id = row['id'] as String;
      final isDeleted = ((row['is_deleted'] as num?)?.toInt() ?? 0) == 1;
      try {
        final updatedAt = _isoOrNow(row['updated_at'] as String?);
        if (isDeleted) {
          await _gateway.upsertRow(
            'wear_history',
            {
              'id': id,
              'user_id': uid,
              'title': row['title'] ?? 'Outfit',
              'updated_at': updatedAt,
              'deleted_at': updatedAt,
            },
            onConflict: 'id',
          );
          await _db.hardDeleteRow(DatabaseHelper.tableWearHistory, uid, id);
        } else {
          final source = (row['source'] as String?) ?? 'catalog';
          final sourceId = (row['source_id'] as String?) ?? '';
          final clothingItemId =
              source == 'wardrobe' && activeClothingIds.contains(sourceId)
                  ? sourceId
                  : null;
          await _gateway.upsertRow(
            'wear_history',
            {
              'id': id,
              'user_id': uid,
              'title': row['title'] ?? 'Outfit',
              'image_path': row['image_path'] ?? '',
              'source': source,
              'source_id': sourceId,
              'clothing_item_id': clothingItemId,
              'worn_at': _isoOrNow(row['worn_at'] as String?),
              'updated_at': updatedAt,
              'deleted_at': null,
            },
            onConflict: 'id',
          );
          await _db.markRowSynced(DatabaseHelper.tableWearHistory, uid, id);
        }
        count++;
      } catch (_) {
        await _db.markRowSyncFailed(DatabaseHelper.tableWearHistory, uid, id);
        rethrow;
      }
    }
    return count;
  }

  // ─── PULL IMPLEMENTATIONS (LAST-WRITE-WINS) ────────────────────────────────

  Future<int> _pullProfiles(String uid) async {
    final remoteRows = await _gateway.fetchRows('profiles', uid);
    if (remoteRows.isEmpty) return 0;
    final remote = remoteRows.first;
    final local =
        await _db.getRawRowById(DatabaseHelper.tableUserProfiles, uid, uid);
    if (!_shouldAcceptRemote(local, remote['updated_at'])) return 0;

    final rawColors = remote['favorite_colors'];
    final colors = rawColors is List
        ? rawColors.map((e) => e.toString()).toList()
        : const <String>[];
    final remotePhoto = remote['photo_path'] as String? ?? '';
    final localPhoto = local?['photo_path'] as String? ?? '';
    final resolvedLocalPhoto =
        localPhoto.isNotEmpty && !SupabaseStorageService.isRemoteStorageRef(localPhoto)
            ? localPhoto
            : remotePhoto;

    await _db.upsertProfile(
      UserProfile(
        userId: uid,
        fullName: remote['full_name'] as String? ?? '',
        email: remote['email'] as String? ?? '',
        city: remote['city'] as String? ?? '',
        preferredStyle: remote['preferred_style'] as String? ?? 'Eastern',
        favoriteColors: colors,
        photoPath: resolvedLocalPhoto,
        updatedAt: _parseUtc(remote['updated_at']),
      ),
      syncStatus: 'synced',
      remotePhotoPath: remotePhoto,
      lastSyncedAt: DateTime.now().toUtc().toIso8601String(),
    );
    return 1;
  }

  Future<int> _pullPreferences(String uid) async {
    final remoteRows = await _gateway.fetchRows('user_preferences', uid);
    if (remoteRows.isEmpty) return 0;
    final remote = remoteRows.first;
    final local =
        await _db.getRawRowById(DatabaseHelper.tableUserPreferences, uid, uid);
    if (!_shouldAcceptRemote(local, remote['updated_at'])) return 0;

    await _db.upsertPreferences(
      userId: uid,
      city: remote['city'] as String? ?? '',
      temperatureUnit: remote['temperature_unit'] as String? ?? 'C',
      useCurrentLocationWeather:
          remote['use_current_location_weather'] == true,
      syncStatus: 'synced',
      updatedAt: _isoOrNow(remote['updated_at']?.toString()),
      lastSyncedAt: DateTime.now().toUtc().toIso8601String(),
    );
    return 1;
  }

  Future<int> _pullClothingItems(String uid) async {
    final remoteRows = await _gateway.fetchRows('clothing_items', uid);
    var pulled = 0;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    for (final remote in remoteRows) {
      final id = remote['id'].toString();
      final local =
          await _db.getRawRowById(DatabaseHelper.tableClothingItems, uid, id);
      if (!_shouldAcceptRemote(local, remote['updated_at'])) continue;

      if (remote['deleted_at'] != null) {
        if (local != null) {
          await _db.hardDeleteRow(DatabaseHelper.tableClothingItems, uid, id);
          pulled++;
        }
        continue;
      }

      final remoteImagePath = remote['image_path'] as String? ?? '';
      final remoteImageUrl = remote['image_url'] as String? ?? remoteImagePath;
      final localImagePath = local?['image_path'] as String? ?? '';
      final resolvedPath =
          localImagePath.isNotEmpty &&
                  !SupabaseStorageService.isRemoteStorageRef(localImagePath)
              ? localImagePath
              : (remoteImageUrl.isNotEmpty ? remoteImageUrl : remoteImagePath);

      final rawOccasions = remote['occasions'];
      final occasions = rawOccasions is List
          ? rawOccasions.map((e) => e.toString()).toList()
          : (rawOccasions is String && rawOccasions.isNotEmpty
              ? rawOccasions.split(',')
              : <String>[]);

      final category = remote['category'] as String? ?? 'Shirts & Tops';
      final rawCategoryId = remote['category_id'] as String?;
      await _db.insertClothingItem(
        uid,
        ClothingItem(
          id: id,
          name: remote['name'] as String? ?? '',
          category: category,
          categoryId: (rawCategoryId != null && rawCategoryId.isNotEmpty)
              ? rawCategoryId
              : ClothingItem.categoryIdFor(category),
          subcategory: remote['subcategory'] as String? ?? '',
          primaryColor: remote['primary_color'] as String? ?? 'White',
          secondaryColor: remote['secondary_color'] as String? ?? '',
          season: remote['season'] as String? ?? 'All',
          occasions: occasions,
          notes: remote['notes'] as String? ?? '',
          imagePath: resolvedPath,
          imageUrl: remoteImageUrl,
          dateAdded: _parseUtc(remote['date_added']),
          updatedAt: _parseUtc(remote['updated_at']),
          syncStatus: 'synced',
          isDemo: remote['is_demo'] == true,
          wearCount: (remote['wear_count'] as num?)?.toInt() ?? 0,
          lastWorn: remote['last_worn'] == null
              ? null
              : DateTime.tryParse(remote['last_worn'].toString()),
        ),
        syncStatus: 'synced',
        remoteImagePath: remoteImagePath,
        lastSyncedAt: nowIso,
      );
      pulled++;
    }
    return pulled;
  }

  Future<int> _pullFavorites(String uid) async {
    final remoteRows = await _gateway.fetchRows('favorites', uid);
    var pulled = 0;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    for (final remote in remoteRows) {
      final id = remote['id'].toString();
      final outfitId = remote['outfit_id'].toString();
      final local =
          await _db.getRawRowById(DatabaseHelper.tableFavorites, uid, id);
      if (!_shouldAcceptRemote(local, remote['updated_at'])) continue;

      if (remote['deleted_at'] != null) {
        if (local != null) {
          await _db.hardDeleteRow(DatabaseHelper.tableFavorites, uid, id);
          pulled++;
        }
        continue;
      }

      await _db.addFavoriteOutfit(
        uid,
        outfitId,
        isDemo: remote['is_demo'] == true,
        syncStatus: 'synced',
        id: id,
        createdAt: remote['created_at']?.toString(),
        updatedAt: remote['updated_at']?.toString(),
        lastSyncedAt: nowIso,
      );
      pulled++;
    }
    return pulled;
  }

  Future<int> _pullSavedOutfits(String uid) async {
    final remoteRows = await _gateway.fetchRows('saved_outfits', uid);
    var pulled = 0;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    for (final remote in remoteRows) {
      final id = remote['id'].toString();
      final local = await _db.getRawRowById(
          DatabaseHelper.tableWardrobeFavorites, uid, id);
      if (!_shouldAcceptRemote(local, remote['updated_at'])) continue;

      if (remote['deleted_at'] != null) {
        if (local != null) {
          await _db.hardDeleteRow(
              DatabaseHelper.tableWardrobeFavorites, uid, id);
          pulled++;
        }
        continue;
      }

      final rawIds = remote['clothing_item_ids'];
      final itemIds = rawIds is List
          ? rawIds.map((e) => e.toString()).toList()
          : const <String>[];
      final rawImages = remote['image_paths'];
      final imagePaths = rawImages is List
          ? rawImages.map((e) => e.toString()).toList()
          : const <String>[];

      await _db.upsertWardrobeFavorite(
        SavedCombo(
          id: id,
          userId: uid,
          name: remote['name'] as String? ?? 'My Combination',
          occasion: remote['occasion'] as String? ?? '',
          season: remote['season'] as String? ?? 'All',
          clothingItemIds: itemIds,
          imagePaths: imagePaths,
          notes: remote['notes'] as String? ?? '',
          isFavorite: remote['is_favorite'] != false,
          createdAt: _parseUtc(remote['created_at']),
          updatedAt: _parseUtc(remote['updated_at']),
        ),
        syncStatus: 'synced',
        lastSyncedAt: nowIso,
      );
      pulled++;
    }
    return pulled;
  }

  Future<int> _pullPlannedOutfits(String uid) async {
    final remoteRows = await _gateway.fetchRows('planned_outfits', uid);
    var pulled = 0;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    for (final remote in remoteRows) {
      final id = remote['id'].toString();
      final local =
          await _db.getRawRowById(DatabaseHelper.tablePlannedOutfits, uid, id);
      if (!_shouldAcceptRemote(local, remote['updated_at'])) continue;

      if (remote['deleted_at'] != null) {
        if (local != null) {
          await _db.hardDeleteRow(DatabaseHelper.tablePlannedOutfits, uid, id);
          pulled++;
        }
        continue;
      }

      final rawIds = remote['clothing_item_ids'];
      final itemIds = rawIds is List
          ? rawIds.map((e) => e.toString()).toList()
          : const <String>[];

      await _db.insertPlannedOutfit(
        uid,
        PlannedOutfit(
          id: id,
          plannedDate: _parseUtc(remote['planned_date']).toLocal(),
          occasion: remote['occasion'] as String? ?? 'Casual',
          season: remote['season'] as String? ?? 'All',
          clothingItemIds: itemIds,
          catalogOutfitId: remote['catalog_outfit_id'] as String? ?? '',
          notes: remote['notes'] as String? ?? '',
          reminderEnabled: remote['reminder_enabled'] == true,
          reminderTime: remote['reminder_time'] as String? ?? '08:00',
          updatedAt: _parseUtc(remote['updated_at']),
        ),
        syncStatus: 'synced',
        lastSyncedAt: nowIso,
      );
      pulled++;
    }
    return pulled;
  }

  Future<int> _pullWearHistory(String uid) async {
    final remoteRows = await _gateway.fetchRows('wear_history', uid);
    var pulled = 0;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    for (final remote in remoteRows) {
      final id = remote['id'].toString();
      final local =
          await _db.getRawRowById(DatabaseHelper.tableWearHistory, uid, id);
      if (!_shouldAcceptRemote(local, remote['updated_at'])) continue;

      if (remote['deleted_at'] != null) {
        if (local != null) {
          await _db.hardDeleteRow(DatabaseHelper.tableWearHistory, uid, id);
          pulled++;
        }
        continue;
      }

      await _db.insertWearRecord(
        WearRecord(
          id: id,
          userId: uid,
          title: remote['title'] as String? ?? 'Outfit',
          imagePath: remote['image_path'] as String? ?? '',
          source: remote['source'] as String? ?? 'catalog',
          sourceId: remote['source_id'] as String? ?? '',
          wornAt: _parseUtc(remote['worn_at']).toLocal(),
        ),
        syncStatus: 'synced',
        lastSyncedAt: nowIso,
        incrementClothingWearCount: false,
      );
      pulled++;
    }
    return pulled;
  }

  // ─── CONFLICT & TIMESTAMP HELPERS ──────────────────────────────────────────

  bool _shouldAcceptRemote(
    Map<String, dynamic>? local,
    dynamic remoteUpdatedAtRaw,
  ) {
    if (local == null) return true;
    final status = (local['sync_status'] as String?) ?? 'pending';
    if (status == 'synced') return true;
    final localUpdated =
        DateTime.tryParse((local['updated_at'] as String?) ?? '');
    final remoteUpdated =
        DateTime.tryParse(remoteUpdatedAtRaw?.toString() ?? '');
    if (localUpdated == null) return true;
    if (remoteUpdated == null) return false;
    return !remoteUpdated.isBefore(localUpdated);
  }

  List<String> _decodeJsonStringList(dynamic raw) {
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        return raw
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    }
    return [];
  }

  String _isoOrNow(String? raw) {
    final parsed = raw == null ? null : DateTime.tryParse(raw);
    return (parsed ?? DateTime.now().toUtc()).toUtc().toIso8601String();
  }

  DateTime _parseUtc(dynamic raw) {
    return DateTime.tryParse(raw?.toString() ?? '')?.toUtc() ??
        DateTime.now().toUtc();
  }
}
