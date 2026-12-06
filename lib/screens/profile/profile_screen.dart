import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/cloudinary_upload_service.dart';
import '../../services/profile_service.dart';
import '../../widgets/shorebird_patch_badge.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/profile_onboarding_dialog.dart';

class ProfileScreen extends StatefulWidget {
  final String email;
  final String fullName;
  final String roleKey;
  final bool embedded;
  final ValueChanged<String>? onAvatarUpdated;

  const ProfileScreen({
    super.key,
    required this.email,
    required this.fullName,
    required this.roleKey,
    this.embedded = false,
    this.onAvatarUpdated,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _profileService = ProfileService();
  final _imagePicker = ImagePicker();

  Map<String, dynamic>? _profile;
  String _avatarData = '';
  bool _loading = true;
  bool _revealSensitive = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final res = await _profileService.fetchProfile(widget.email);
      final rawProf = res['profile'];
      final rawUser = res['user'];
      if (mounted) {
        setState(() {
          if (rawUser is Map) {
            _avatarData = (rawUser['avatar_data'] ?? '').toString();
          }
          if (rawProf is Map<String, dynamic>) {
            _profile = rawProf;
          } else if (rawProf is Map) {
            _profile = Map<String, dynamic>.from(rawProf);
          } else {
            _profile = null;
          }
        });
      }
    } catch (_) {
      // Keep existing state on network retry
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editProfile() async {
    final p = _profile ?? {};
    final rawName = (p['full_name'] ?? '').toString().trim();
    await showProfileOnboardingPopup(
      context: context,
      email: widget.email,
      initialFullName: rawName.isNotEmpty ? rawName : widget.fullName,
      roleKey: widget.roleKey,
      isMandatory: false,
    );
    if (!mounted) return;
    await _loadProfile();
  }

  String _optimizeCloudinaryUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.contains('res.cloudinary.com/') &&
        trimmed.contains('/image/upload/') &&
        !trimmed.contains('f_auto')) {
      return trimmed.replaceFirst(
        '/image/upload/',
        '/image/upload/f_auto,q_auto/',
      );
    }
    return trimmed;
  }

  Future<void> _openAvatarStudio(
    EleesaPalette palette,
    String displayName,
  ) async {
    final isCloudinaryAvatar = _avatarData.contains('res.cloudinary.com/');
    final urlController = TextEditingController(
      text: (_avatarData.startsWith('http') && !isCloudinaryAvatar)
          ? _avatarData
          : '',
    );
    String? selectedPreset =
        _avatarData.startsWith('preset:') ? _avatarData : null;
    String? uploadedPhotoUrl = isCloudinaryAvatar ? _avatarData : null;
    bool uploadingPhoto = false;
    bool saving = false;

    final presets = [
      {
        'id': 'preset:cyan',
        'label': 'Cyan Pulse',
        'color': const Color(0xFF00E5FF),
      },
      {
        'id': 'preset:amber',
        'label': '3-Phase Amber',
        'color': const Color(0xFFF59E0B),
      },
      {
        'id': 'preset:emerald',
        'label': 'Grid Emerald',
        'color': const Color(0xFF10B981),
      },
      {
        'id': 'preset:cobalt',
        'label': 'Cobalt Core',
        'color': const Color(0xFF3B82F6),
      },
      {
        'id': 'preset:violet',
        'label': 'Plasma Violet',
        'color': const Color(0xFF8B5CF6),
      },
      {
        'id': 'preset:crimson',
        'label': 'High-Volt Red',
        'color': const Color(0xFFEF4444),
      },
    ];

    final emerald =
        palette.isDark ? const Color(0xFF34D399) : const Color(0xFF059669);

    Future<void> pickDevicePhoto(
      ImageSource source,
      StateSetter setModalState,
    ) async {
      if (uploadingPhoto || saving) return;
      try {
        final XFile? file = await _imagePicker.pickImage(
          source: source,
          maxWidth: 600,
          maxHeight: 600,
          imageQuality: 85,
        );
        if (file == null) return;
        final Uint8List bytes = await file.readAsBytes();
        if (bytes.isEmpty) return;

        if (bytes.lengthInBytes > 6 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Please select an image smaller than 6 MB.'),
              ),
            );
          }
          return;
        }

        setModalState(() => uploadingPhoto = true);

        final secureUrl = await CloudinaryUploadService.uploadBytes(
          bytes,
          filename: file.name.isNotEmpty ? file.name : 'eleesa_avatar.jpg',
          folder: 'eleesa_avatars',
        );

        setModalState(() {
          uploadedPhotoUrl = secureUrl;
          selectedPreset = null;
          uploadingPhoto = false;
          urlController.clear();
        });
      } catch (e) {
        setModalState(() => uploadingPhoto = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Photo upload failed: ${e.toString().replaceFirst('Exception: ', '')}',
              ),
            ),
          );
        }
      }
    }

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: palette.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (ctx) {
          return StatefulBuilder(
            builder: (ctx, setModalState) {
              final previewData = urlController.text.trim().isNotEmpty
                  ? urlController.text.trim()
                  : (uploadedPhotoUrl ??
                      selectedPreset ??
                      (_avatarData.isNotEmpty ? _avatarData : 'preset:cyan'));

              return Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: palette.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          _renderAvatarCircle(
                            avatarValue: previewData,
                            displayName: displayName,
                            palette: palette,
                            radius: 28,
                            showCameraBadge: false,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PROFILE PHOTO & CREST STUDIO',
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Upload from Phone or Pick a Badge',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Real Phone Photo Pickers (Gallery + Camera -> Cloudinary)
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: (saving || uploadingPhoto)
                                  ? null
                                  : () => pickDevicePhoto(
                                        ImageSource.gallery,
                                        setModalState,
                                      ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    palette.accent.withValues(alpha: 0.14),
                                foregroundColor: palette.accent,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color:
                                        palette.accent.withValues(alpha: 0.5),
                                  ),
                                ),
                              ),
                              icon: uploadingPhoto
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: palette.accent,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.photo_library_rounded,
                                      size: 19,
                                    ),
                              label: Text(
                                uploadingPhoto
                                    ? 'Uploading...'
                                    : 'Gallery Photo',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: (saving || uploadingPhoto)
                                  ? null
                                  : () => pickDevicePhoto(
                                        ImageSource.camera,
                                        setModalState,
                                      ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: emerald.withValues(alpha: 0.14),
                                foregroundColor: emerald,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: emerald.withValues(alpha: 0.5),
                                  ),
                                ),
                              ),
                              icon: const Icon(
                                Icons.camera_alt_rounded,
                                size: 19,
                              ),
                              label: const Text(
                                'Take Photo',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      Text(
                        'OR SELECT AN ELEESA CIRCUIT BADGE',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in presets)
                            GestureDetector(
                              onTap: (saving || uploadingPhoto)
                                  ? null
                                  : () {
                                      setModalState(() {
                                        selectedPreset = item['id'] as String;
                                        uploadedPhotoUrl = null;
                                        urlController.clear();
                                      });
                                    },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: uploadedPhotoUrl == null &&
                                          selectedPreset == item['id'] &&
                                          urlController.text.isEmpty
                                      ? (item['color'] as Color)
                                          .withValues(alpha: 0.18)
                                      : palette.canvas,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: uploadedPhotoUrl == null &&
                                            selectedPreset == item['id'] &&
                                            urlController.text.isEmpty
                                        ? (item['color'] as Color)
                                        : palette.border,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 7,
                                      backgroundColor: item['color'] as Color,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      item['label'] as String,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: urlController,
                        enabled: !saving && !uploadingPhoto,
                        onChanged: (_) => setModalState(() {
                          if (urlController.text.trim().isNotEmpty) {
                            uploadedPhotoUrl = null;
                            selectedPreset = null;
                          }
                        }),
                        style:
                            TextStyle(color: palette.textPrimary, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Or paste direct Photo URL (https://...)',
                          labelStyle: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12.5,
                          ),
                          filled: true,
                          fillColor: palette.canvas,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: palette.border),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: palette.accent),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: (saving || uploadingPhoto)
                            ? null
                            : () async {
                                setModalState(() => saving = true);
                                final chosen = previewData;
                                try {
                                  final saved =
                                      await _profileService.uploadAvatar(
                                    email: widget.email,
                                    avatarData: chosen,
                                  );
                                  if (mounted) {
                                    setState(() => _avatarData = saved);
                                    widget.onAvatarUpdated?.call(saved);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: palette.isDark
                                            ? const Color(0xFF1E293B)
                                            : const Color(0xFF0F172A),
                                        behavior: SnackBarBehavior.floating,
                                        content: const Text(
                                          'Profile picture updated!',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                      ),
                                    );
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx);
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          e.toString().replaceFirst(
                                                'Exception: ',
                                                '',
                                              ),
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setModalState(() => saving = false);
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: palette.isDark
                              ? const Color(0xFF061018)
                              : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: Icon(
                          (saving || uploadingPhoto)
                              ? Icons.sync_rounded
                              : Icons.check_circle_rounded,
                          size: 19,
                        ),
                        label: Text(
                          uploadingPhoto
                              ? 'Uploading Photo to Cloudinary...'
                              : (saving
                                  ? 'Saving Profile Picture...'
                                  : 'Save Profile Picture'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      urlController.dispose();
    }
  }

  Widget _renderAvatarCircle({
    required String avatarValue,
    required String displayName,
    required EleesaPalette palette,
    double radius = 30,
    bool showCameraBadge = true,
  }) {
    final initial =
        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'E';

    Widget coreAvatar;

    if (avatarValue.startsWith('http://') ||
        avatarValue.startsWith('https://')) {
      coreAvatar = ClipOval(
        child: Container(
          width: radius * 2,
          height: radius * 2,
          color: palette.accent.withValues(alpha: 0.2),
          child: Image.network(
            _optimizeCloudinaryUrl(avatarValue),
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                _presetAvatarCircle(initial, palette.accent, radius),
          ),
        ),
      );
    } else if (avatarValue.startsWith('data:image')) {
      Uint8List? decoded;
      try {
        decoded = base64Decode(avatarValue.split(',').last);
      } catch (_) {}
      if (decoded != null) {
        coreAvatar = CircleAvatar(
          radius: radius,
          backgroundColor: palette.accent.withValues(alpha: 0.2),
          backgroundImage: MemoryImage(decoded),
        );
      } else {
        coreAvatar = _presetAvatarCircle(initial, palette.accent, radius);
      }
    } else {
      Color ringColor = palette.accent;
      if (avatarValue == 'preset:amber') ringColor = const Color(0xFFF59E0B);
      if (avatarValue == 'preset:emerald') ringColor = const Color(0xFF10B981);
      if (avatarValue == 'preset:cobalt') ringColor = const Color(0xFF3B82F6);
      if (avatarValue == 'preset:violet') ringColor = const Color(0xFF8B5CF6);
      if (avatarValue == 'preset:crimson') ringColor = const Color(0xFFEF4444);
      coreAvatar = _presetAvatarCircle(initial, ringColor, radius);
    }

    if (!showCameraBadge) return coreAvatar;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        coreAvatar,
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
              border: Border.all(color: palette.surface, width: 2),
            ),
            child: Icon(
              Icons.camera_alt_rounded,
              size: 12,
              color: palette.isDark ? const Color(0xFF061018) : Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _presetAvatarCircle(String initial, Color ringColor, double radius) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ringColor.withValues(alpha: 0.18),
        border: Border.all(color: ringColor, width: 2.2),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: ringColor,
          fontWeight: FontWeight.w900,
          fontSize: radius * 0.78,
        ),
      ),
    );
  }

  String _val(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    return s.isEmpty ? 'Not set' : s;
  }

  String _sensitiveVal(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty) return 'Not set';
    return _revealSensitive ? s : '\u2022' * 10;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final palette = eleesaTheme.paletteForRole(widget.roleKey);
        final p = _profile ?? {};
        final normalizedRole = widget.roleKey.toLowerCase().trim();
        final isStudent =
            normalizedRole == 'student' || normalizedRole == 'executive';
        final rawName = (p['full_name'] ?? '').toString().trim();
        final displayName =
            rawName.isNotEmpty ? rawName : _val(widget.fullName);

        final blue =
            palette.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
        final emerald =
            palette.isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
        final amber =
            palette.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
        final violet =
            palette.isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
        final coral =
            palette.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

        final bodyContent = _loading
            ? Center(child: CircularProgressIndicator(color: palette.accent))
            : RefreshIndicator(
                onRefresh: _loadProfile,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                  children: [
                    // Hero Student/Staff Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: palette.isDark
                              ? [
                                  const Color(0xFF0F2942),
                                  const Color(0xFF161A22),
                                ]
                              : [
                                  const Color(0xFFE0F2FE),
                                  Colors.white,
                                ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: palette.accent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () =>
                                _openAvatarStudio(palette, displayName),
                            child: _renderAvatarCircle(
                              avatarValue: _avatarData,
                              displayName: displayName,
                              palette: palette,
                              radius: 31,
                              showCameraBadge: true,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        palette.accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'AES-256-GCM \u2022 ${widget.roleKey.toUpperCase()}',
                                    style: TextStyle(
                                      color: palette.accent,
                                      fontSize: 10.5,
                                      letterSpacing: 0.8,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 7),
                                GestureDetector(
                                  onTap: () =>
                                      _openAvatarStudio(palette, displayName),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.add_a_photo_rounded,
                                        size: 14,
                                        color: palette.accent,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Upload Photo / Badge',
                                        style: TextStyle(
                                          color: palette.accent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => setState(
                              () => _revealSensitive = !_revealSensitive,
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: palette.accent.withValues(alpha: 0.6),
                              ),
                              foregroundColor: palette.accent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: Icon(
                              _revealSensitive
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 16,
                            ),
                            label: Text(
                              _revealSensitive ? 'Hide' : 'Reveal',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    _tile(
                      palette,
                      icon: Icons.badge_rounded,
                      badgeColor: blue,
                      label: 'Full Name',
                      value: displayName,
                    ),
                    _tile(
                      palette,
                      icon: Icons.alternate_email_rounded,
                      badgeColor: violet,
                      label: 'Email Address',
                      value: widget.email,
                    ),
                    if (isStudent) ...[
                      _tile(
                        palette,
                        icon: Icons.tag_rounded,
                        badgeColor: emerald,
                        label: 'Student Index Number',
                        value: _val(p['index_number']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.school_rounded,
                        badgeColor: amber,
                        label: 'Academic Level',
                        value: p['level'] != null &&
                                p['level'].toString().isNotEmpty
                            ? 'Level ${p['level']}'
                            : 'Level Not set',
                      ),
                      _tile(
                        palette,
                        icon: Icons.bolt_rounded,
                        badgeColor: blue,
                        label: 'Specialization',
                        value: _val(p['specialization']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.person_outline_rounded,
                        badgeColor: violet,
                        label: 'Gender',
                        value: _val(p['gender']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.cake_rounded,
                        badgeColor: amber,
                        label: 'Date of Birth (Encrypted)',
                        value: _sensitiveVal(p['dob']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.phone_android_rounded,
                        badgeColor: emerald,
                        label: 'Phone Number (Encrypted)',
                        value: _sensitiveVal(p['phone']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.home_work_rounded,
                        badgeColor: blue,
                        label: 'Hostel / Residence (Encrypted)',
                        value: _sensitiveVal(p['hostel']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.emergency_rounded,
                        badgeColor: coral,
                        label: 'Guardian Emergency Contact (Encrypted)',
                        value: _sensitiveVal(p['emergency_contact']),
                      ),
                    ] else ...[
                      _tile(
                        palette,
                        icon: Icons.badge_outlined,
                        badgeColor: emerald,
                        label: 'Staff ID',
                        value: _val(p['staff_id']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.workspace_premium_rounded,
                        badgeColor: amber,
                        label: 'Academic Title',
                        value: _val(p['academic_title']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.bolt_rounded,
                        badgeColor: blue,
                        label: 'Specialization',
                        value: _val(p['specialization']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.schedule_rounded,
                        badgeColor: violet,
                        label: 'Office Hours',
                        value: _val(p['office_hours']),
                      ),
                      _tile(
                        palette,
                        icon: Icons.call_rounded,
                        badgeColor: coral,
                        label: 'Office Line (Encrypted)',
                        value: _sensitiveVal(p['office_line']),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _editProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: palette.isDark
                            ? const Color(0xFF061018)
                            : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.edit_note_rounded, size: 20),
                      label: const Text(
                        'Edit Encrypted Profile',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Center(child: ShorebirdPatchBadge()),
                  ],
                ),
              );

        if (widget.embedded) {
          return Container(color: palette.canvas, child: bodyContent);
        }

        return Scaffold(
          backgroundColor: palette.canvas,
          appBar: AppBar(
            title: const Text(
              'Encrypted Profile Vault',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            backgroundColor: palette.surface,
            foregroundColor: palette.textPrimary,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            actions: [
              TextButton.icon(
                onPressed: () =>
                    setState(() => _revealSensitive = !_revealSensitive),
                icon: Icon(
                  _revealSensitive
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 17,
                  color: palette.accent,
                ),
                label: Text(
                  _revealSensitive ? 'Hide PII' : 'Reveal PII',
                  style: TextStyle(
                    color: palette.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          body: bodyContent,
        );
      },
    );
  }

  Widget _tile(
    EleesaPalette palette, {
    required IconData icon,
    required Color badgeColor,
    required String label,
    required String value,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: badgeColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}