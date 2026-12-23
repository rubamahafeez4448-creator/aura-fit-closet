import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/supabase_storage_service.dart';
import '../style/app_style.dart';

/// Displays a fashion photo from an asset path, a local file, a data URI,
/// a remote HTTP URL, a Supabase Storage reference, or a fallback.
class FashionImage extends StatelessWidget {
  final String? path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? overlay;

  const FashionImage({
    super.key,
    this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.overlay,
  });

  static const String fallbackAsset = 'assets/images/fallback.jpg';

  @override
  Widget build(BuildContext context) {
    final image = _buildImage();
    final clipped = borderRadius != null
        ? ClipRRect(borderRadius: borderRadius!, child: image)
        : image;
    if (overlay == null) return clipped;
    return Stack(
      fit: StackFit.expand,
      children: [
        clipped,
        overlay!,
      ],
    );
  }

  Widget _buildImage() {
    final resolved = (path ?? '').trim();
    if (resolved.startsWith('assets/')) {
      return Image.asset(
        resolved,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    if (resolved.startsWith('data:image')) {
      try {
        final commaIdx = resolved.indexOf(',');
        if (commaIdx != -1) {
          final bytes = base64Decode(resolved.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _fallback(),
          );
        }
      } catch (_) {}
    }
    if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
      return Image.network(
        resolved,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    if (SupabaseStorageService.isRemoteStorageRef(resolved)) {
      return FutureBuilder<String?>(
        future: SupabaseStorageService().resolveSignedUrl(resolved),
        builder: (context, snapshot) {
          final url = snapshot.data;
          if (url == null || url.isEmpty) {
            return _fallback();
          }
          return Image.network(
            url,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _fallback(),
          );
        },
      );
    }
    if (!kIsWeb && resolved.isNotEmpty) {
      try {
        final file = File(resolved);
        if (file.existsSync()) {
          return Image.file(
            file,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _fallback(),
          );
        }
      } catch (_) {}
    }
    return _fallback();
  }

  Widget _fallback() {
    return Image.asset(
      fallbackAsset,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => Container(
        width: width,
        height: height,
        color: AppStyle.lightPink,
        child: const Icon(Icons.checkroom, color: AppStyle.dustyPink, size: 36),
      ),
    );
  }
}
