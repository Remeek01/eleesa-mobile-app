import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

class EleesaAvatar extends StatelessWidget {
  final String name;
  final String? avatarData;
  final double radius;
  final Color accentColor;
  final VoidCallback? onTap;
  final bool showCameraBadge;

  const EleesaAvatar({
    super.key,
    required this.name,
    this.avatarData,
    this.radius = 22,
    this.accentColor = const Color(0xFF00E5FF),
    this.onTap,
    this.showCameraBadge = false,
  });

  Uint8List? _decodeBytes(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      final commaIdx = trimmed.indexOf(',');
      final cleanB64 = (trimmed.startsWith('data:') && commaIdx != -1)
          ? trimmed.substring(commaIdx + 1)
          : trimmed;
      return base64Decode(cleanB64);
    } catch (_) {
      return null;
    }
  }

  String _initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'E';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decodeBytes(avatarData);
    final Widget avatar = CircleAvatar(
      radius: radius,
      backgroundColor: accentColor.withValues(alpha: 0.18),
      backgroundImage: bytes != null ? MemoryImage(bytes) : null,
      onBackgroundImageError: bytes != null ? (_, __) {} : null,
      child: bytes == null
          ? Text(
              _initials(name),
              style: TextStyle(
                color: accentColor,
                fontWeight: FontWeight.bold,
                fontSize: radius * 0.72,
              ),
            )
          : null,
    );

    final Widget decorated = showCameraBadge
        ? Stack(
            clipBehavior: Clip.none,
            children: [
              avatar,
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF0A111C), width: 1.5),
                  ),
                  child: const Icon(
                    Icons.camera_alt,
                    size: 11,
                    color: Color(0xFF061018),
                  ),
                ),
              ),
            ],
          )
        : avatar;

    if (onTap == null) return decorated;
    return GestureDetector(onTap: onTap, child: decorated);
  }
}