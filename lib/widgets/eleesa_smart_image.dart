import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

class EleesaSmartImage extends StatelessWidget {
  final String? imageSource;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? fallback;

  const EleesaSmartImage({
    super.key,
    required this.imageSource,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.fallback,
  });

  String _optimizeCloudinaryUrl(String rawUrl) {
    if (rawUrl.contains('res.cloudinary.com/') &&
        rawUrl.contains('/image/upload/') &&
        !rawUrl.contains('f_auto')) {
      return rawUrl.replaceFirst(
        '/image/upload/',
        '/image/upload/f_auto,q_auto/',
      );
    }
    return rawUrl;
  }

  Uint8List? _decodeLegacyBase64(String raw) {
    try {
      final cleaned = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(cleaned.replaceAll(RegExp(r'\s+'), ''));
    } catch (_) {
      return null;
    }
  }

  Widget _buildFallback() {
    return fallback ??
        Container(
          width: width,
          height: height,
          color: const Color(0xFF1E293B),
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_not_supported_outlined,
            color: Color(0xFF64748B),
            size: 26,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final src = (imageSource ?? '').trim();
    if (src.isEmpty) return _buildFallback();

    Widget child;

    if (src.startsWith('http://') || src.startsWith('https://')) {
      final optimizedUrl = _optimizeCloudinaryUrl(src);
      child = Image.network(
        optimizedUrl,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, widget, progress) {
          if (progress == null) return widget;
          return Container(
            width: width,
            height: height,
            color: const Color(0xFF0F172A),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    } else {
      final bytes = _decodeLegacyBase64(src);
      if (bytes == null || bytes.isEmpty) return _buildFallback();
      child = Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: child);
    }
    return child;
  }
}