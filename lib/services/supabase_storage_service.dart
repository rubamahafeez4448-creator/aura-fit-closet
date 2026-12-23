import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Handles uploading, signed URL retrieval, and deletion of private user images
/// in the `wardrobe-images` Supabase Storage bucket.
class SupabaseStorageService {
  static final SupabaseStorageService _instance =
      SupabaseStorageService._internal();
  factory SupabaseStorageService() => _instance;
  SupabaseStorageService._internal();

  static const String bucketName = 'wardrobe-images';
  static const String storagePrefix = 'storage://$bucketName/';

  final Map<String, _CachedSignedUrl> _signedUrlCache = {};

  /// Returns true if [path] points to a remote Supabase Storage object.
  static bool isRemoteStorageRef(String path) {
    final trimmed = path.trim();
    return trimmed.startsWith(storagePrefix);
  }

  /// Extracts the object key inside `wardrobe-images` from a storage ref.
  static String? extractObjectPath(String path) {
    final trimmed = path.trim();
    if (trimmed.startsWith(storagePrefix)) {
      return trimmed.substring(storagePrefix.length);
    }
    return null;
  }

  static String toStorageRef(String objectPath) => '$storagePrefix$objectPath';

  /// Returns true if [path] is a local file or data URI that should be uploaded.
  static bool isLocalUploadable(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith('assets/')) return false;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return false;
    }
    if (isRemoteStorageRef(trimmed)) return false;
    return true;
  }

  /// Uploads a clothing item image and returns its `storage://wardrobe-images/...`
  /// reference, or null if upload is skipped (e.g. asset/empty/unauthenticated).
  Future<String?> uploadClothingImage({
    required String userId,
    required String itemId,
    required String localPath,
  }) async {
    if (!isLocalUploadable(localPath)) {
      return isRemoteStorageRef(localPath) ? localPath : null;
    }
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final payload = await _readImagePayload(localPath);
    if (payload == null) return null;

    final objectPath = '$userId/clothing/$itemId${payload.extension}';
    await client.storage.from(bucketName).uploadBinary(
          objectPath,
          payload.bytes,
          fileOptions: FileOptions(
            contentType: payload.contentType,
            upsert: true,
          ),
        );
    _signedUrlCache.remove(objectPath);
    return toStorageRef(objectPath);
  }

  /// Uploads a user's profile avatar and returns its storage reference.
  Future<String?> uploadProfilePhoto({
    required String userId,
    required String localPath,
  }) async {
    if (!isLocalUploadable(localPath)) {
      return isRemoteStorageRef(localPath) ? localPath : null;
    }
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final payload = await _readImagePayload(localPath);
    if (payload == null) return null;

    final objectPath = '$userId/profile/avatar${payload.extension}';
    await client.storage.from(bucketName).uploadBinary(
          objectPath,
          payload.bytes,
          fileOptions: FileOptions(
            contentType: payload.contentType,
            upsert: true,
          ),
        );
    _signedUrlCache.remove(objectPath);
    return toStorageRef(objectPath);
  }

  /// Resolves a `storage://wardrobe-images/...` ref to a time-limited signed URL.
  Future<String?> resolveSignedUrl(String path) async {
    final trimmed = path.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final objectPath = extractObjectPath(trimmed);
    if (objectPath == null || objectPath.isEmpty) return null;

    final cached = _signedUrlCache[objectPath];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.url;
    }

    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    try {
      final url = await client.storage
          .from(bucketName)
          .createSignedUrl(objectPath, 3600);
      _signedUrlCache[objectPath] = _CachedSignedUrl(
        url: url,
        expiresAt: DateTime.now().add(const Duration(minutes: 50)),
      );
      return url;
    } catch (_) {
      return null;
    }
  }

  /// Deletes a remote object from `wardrobe-images` if [path] is a storage ref.
  Future<void> deleteRemoteImage(String path) async {
    final objectPath = extractObjectPath(path);
    if (objectPath == null || objectPath.isEmpty) return;

    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    _signedUrlCache.remove(objectPath);
    await client.storage.from(bucketName).remove([objectPath]);
  }

  void clearCache() {
    _signedUrlCache.clear();
  }

  Future<_ImagePayload?> _readImagePayload(String source) async {
    final trimmed = source.trim();
    if (trimmed.startsWith('data:image')) {
      final commaIdx = trimmed.indexOf(',');
      if (commaIdx == -1) return null;
      final header = trimmed.substring(5, commaIdx); // image/png;base64
      final mime = header.split(';').first.toLowerCase();
      final bytes = base64Decode(trimmed.substring(commaIdx + 1));
      final ext = switch (mime) {
        'image/png' => '.png',
        'image/webp' => '.webp',
        'image/gif' => '.gif',
        _ => '.jpg',
      };
      return _ImagePayload(bytes: bytes, contentType: mime, extension: ext);
    }

    if (kIsWeb) return null;
    final file = File(trimmed);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    final ext = p.extension(trimmed).toLowerCase();
    final normalizedExt = switch (ext) {
      '.png' => '.png',
      '.webp' => '.webp',
      '.gif' => '.gif',
      _ => '.jpg',
    };
    final mime = switch (normalizedExt) {
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      '.gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    return _ImagePayload(
      bytes: bytes,
      contentType: mime,
      extension: normalizedExt,
    );
  }
}

class _ImagePayload {
  final Uint8List bytes;
  final String contentType;
  final String extension;

  const _ImagePayload({
    required this.bytes,
    required this.contentType,
    required this.extension,
  });
}

class _CachedSignedUrl {
  final String url;
  final DateTime expiresAt;

  const _CachedSignedUrl({
    required this.url,
    required this.expiresAt,
  });
}
