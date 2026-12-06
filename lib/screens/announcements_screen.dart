import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/announcement.dart';
import '../services/api_service.dart';
import '../services/cloudinary_upload_service.dart';
import '../theme/theme_controller.dart';
import '../widgets/electric_glass_nav.dart';
import '../widgets/full_screen_gallery_viewer.dart';
import '../widgets/content_owner_actions.dart';

class AnnouncementsScreen extends StatefulWidget {
  final String userRole;
  final String userName;
  final String userEmail;
  final bool embedded;

  const AnnouncementsScreen({
    super.key,
    this.userRole = 'visitor',
    this.userName = 'Visitor',
    this.userEmail = '',
    this.embedded = false,
  });

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  final _apiService = ApiService();
  final _picker = ImagePicker();
  final Set<int> _rsvpBusyIds = <int>{};

  List<Announcement> _notices = [];
  String _selectedCategory = 'All';
  bool _loading = true;
  String? _error;

  static const List<String> _categories = [
    'All',
    'Academic',
    'IEEE / GhIE',
    'Event',
    'Urgent',
  ];

  static const List<(String value, String label)> _audiences = [
    ('all_users', 'Everyone (All)'),
    ('lecturers', 'Lecturers Only'),
    ('students', 'Students Only'),
    ('level_100', 'Level 100'),
    ('level_200', 'Level 200'),
    ('level_300', 'Level 300'),
    ('level_400', 'Level 400'),
  ];

  bool get _canPublish {
    final r = widget.userRole.toLowerCase().trim();
    return r == 'executive' ||
        r == 'lecturer' ||
        r == 'hod_admin' ||
        r == 'hodadmin' ||
        r == 'hod';
  }

  bool get _isHod {
    final r = widget.userRole.toLowerCase().trim();
    return r == 'hod' || r == 'hod_admin' || r == 'hodadmin';
  }

  bool get _isLoggedIn => widget.userEmail.trim().isNotEmpty;

  bool _canModifyNotice(Announcement notice) {
    if (!_isLoggedIn) return false;
    if (_isHod) return true;
    final me = widget.userEmail.toLowerCase().trim();
    final ownerEmail = (notice.authorEmail ?? '').toLowerCase().trim();
    if (ownerEmail.isNotEmpty) return me == ownerEmail;
    return notice.authorName.toLowerCase().trim() ==
        widget.userName.toLowerCase().trim();
  }

  @override
  void initState() {
    super.initState();
    _loadNotices();
  }

  Future<void> _loadNotices() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final items = await _apiService.fetchNotices(
        userEmail: _isLoggedIn ? widget.userEmail : null,
      );
      if (!mounted) return;
      setState(() {
        _notices = items;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  (IconData, Color) _categoryVisuals(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('urgent') || lower.contains('alert')) {
      return (Icons.notification_important_rounded, EleesaIconColors.coral);
    }
    if (lower.contains('ieee') || lower.contains('ghie')) {
      return (Icons.bolt_rounded, EleesaIconColors.cyan);
    }
    if (lower.contains('event') || lower.contains('competition')) {
      return (Icons.emoji_events_rounded, EleesaIconColors.violet);
    }
    return (Icons.school_rounded, EleesaIconColors.blue);
  }

  Future<void> _handleDeleteNotice(Announcement notice) async {
    try {
      await _apiService.deleteNotice(
        noticeId: notice.id,
        userEmail: widget.userEmail,
        userRole: widget.userRole,
      );
      if (!mounted) return;
      setState(() {
        _notices.removeWhere((n) => n.id == notice.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notice deleted.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _handleRsvpTap(Announcement notice) async {
    if (!_isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Sign in to your ELEESA Hub account to RSVP for events.'),
        ),
      );
      return;
    }

    if (_rsvpBusyIds.contains(notice.id)) return;
    HapticFeedback.selectionClick();

    final index = _notices.indexWhere((n) => n.id == notice.id);
    if (index == -1) return;

    final previous = _notices[index];
    final nextAttending = !previous.isAttending;
    final nextCount =
        (previous.rsvpCount + (nextAttending ? 1 : -1)).clamp(0, 99999);

    setState(() {
      _rsvpBusyIds.add(notice.id);
      _notices[index] = previous.copyWith(
        isAttending: nextAttending,
        rsvpCount: nextCount,
      );
    });

    try {
      final res = await _apiService.toggleNoticeRsvp(
        noticeId: notice.id,
        userEmail: widget.userEmail,
        userName: widget.userName,
      );

      if (!mounted) return;
      final serverCount =
          res['rsvp_count'] ?? res['rsvps'] ?? res['attendees_count'];
      final serverAttending = res['is_attending'] ?? res['rsvped'];

      setState(() {
        final currentIdx = _notices.indexWhere((n) => n.id == notice.id);
        if (currentIdx != -1) {
          _notices[currentIdx] = _notices[currentIdx].copyWith(
            rsvpCount: serverCount is int
                ? serverCount
                : int.tryParse(serverCount?.toString() ?? '') ?? nextCount,
            isAttending:
                serverAttending is bool ? serverAttending : nextAttending,
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final rollbackIdx = _notices.indexWhere((n) => n.id == notice.id);
        if (rollbackIdx != -1) {
          _notices[rollbackIdx] = previous;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _rsvpBusyIds.remove(notice.id));
      }
    }
  }

  void _openComposerSheet(EleesaPalette p, {Announcement? existing}) {
    final isEditing = existing != null;
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final eventDateCtrl =
        TextEditingController(text: existing?.eventDate ?? '');
    String chosenCategory =
        existing != null && _categories.contains(existing.category)
            ? existing.category
            : 'Academic';
    String chosenAudience = 'all_users';
    String? attachedImage = existing?.imageUrl;
    bool uploadingFlyer = false;
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final bottomPadding = MediaQuery.of(context).viewInsets.bottom;

            Future<void> pickFlyer() async {
              if (uploadingFlyer || submitting) return;
              try {
                final picked = await _picker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1440,
                  imageQuality: 85,
                );
                if (picked == null) return;
                final bytes = await picked.readAsBytes();
                if (bytes.isEmpty) return;

                if (bytes.lengthInBytes > 8 * 1024 * 1024) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: const Text('Please select an image under 8 MB.'),
                      backgroundColor: Colors.red.shade700,
                    ),
                  );
                  return;
                }

                setSheetState(() => uploadingFlyer = true);

                final secureUrl = await CloudinaryUploadService.uploadBytes(
                  bytes,
                  filename: picked.name.isNotEmpty
                      ? picked.name
                      : 'eleesa_notice_flyer.jpg',
                  folder: 'eleesa_notices',
                );

                if (!sheetContext.mounted) return;
                setSheetState(() {
                  attachedImage = secureUrl;
                  uploadingFlyer = false;
                });
              } catch (e) {
                if (!sheetContext.mounted) return;
                setSheetState(() => uploadingFlyer = false);
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Flyer upload failed: ${e.toString().replaceFirst('Exception: ', '')}',
                    ),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
              }
            }

            return Padding(
              padding: EdgeInsets.only(bottom: bottomPadding),
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    decoration: BoxDecoration(
                      color: p.surface.withValues(alpha: 0.92),
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(24)),
                      border: Border(
                        top: BorderSide(
                          color: p.accent.withValues(alpha: 0.5),
                          width: 1.4,
                        ),
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 42,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: p.textSecondary.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                EleesaColoredIcon(
                                  isEditing
                                      ? Icons.edit_note_rounded
                                      : Icons.campaign_rounded,
                                  color: p.accent,
                                  secondaryColor: EleesaIconColors.amber,
                                  size: 36,
                                  iconSize: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    isEditing
                                        ? 'Edit Department Notice'
                                        : 'Broadcast Department Notice',
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    widget.userRole.toUpperCase(),
                                    style: TextStyle(
                                      color: p.accent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: titleCtrl,
                              style: TextStyle(color: p.textPrimary),
                              decoration: InputDecoration(
                                labelText: 'Notice Headline',
                                labelStyle: TextStyle(color: p.textSecondary),
                                prefixIcon: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: EleesaColoredIcon(
                                    Icons.title_rounded,
                                    color: p.accent,
                                    size: 28,
                                    iconSize: 15,
                                    borderRadius: 8,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderSide: BorderSide(color: p.border),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderSide:
                                      BorderSide(color: p.accent, width: 1.5),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().length < 4)
                                      ? 'Enter a clear notice title'
                                      : null,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'CATEGORY',
                              style: TextStyle(
                                color: p.accent,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: _categories
                                  .where((c) => c != 'All')
                                  .map((cat) {
                                final selected = chosenCategory == cat;
                                final (_, catColor) = _categoryVisuals(cat);
                                return ChoiceChip(
                                  label: Text(cat),
                                  selected: selected,
                                  selectedColor:
                                      catColor.withValues(alpha: 0.22),
                                  backgroundColor: p.canvas,
                                  side: BorderSide(
                                    color: selected ? catColor : p.border,
                                  ),
                                  labelStyle: TextStyle(
                                    color:
                                        selected ? catColor : p.textSecondary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                  onSelected: (_) => setSheetState(
                                    () => chosenCategory = cat,
                                  ),
                                );
                              }).toList(),
                            ),
                            if (!isEditing) ...[
                              const SizedBox(height: 12),
                              Text(
                                'NOTIFY AUDIENCE',
                                style: TextStyle(
                                  color: p.accent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: _audiences.map((aud) {
                                  final (value, label) = aud;
                                  final selected = chosenAudience == value;
                                  return ChoiceChip(
                                    label: Text(label),
                                    selected: selected,
                                    selectedColor:
                                        p.accent.withValues(alpha: 0.22),
                                    backgroundColor: p.canvas,
                                    side: BorderSide(
                                      color: selected ? p.accent : p.border,
                                    ),
                                    labelStyle: TextStyle(
                                      color:
                                          selected ? p.accent : p.textSecondary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                    onSelected: (_) => setSheetState(
                                      () => chosenAudience = value,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                            const SizedBox(height: 12),
                            // Event Flyer / Picture Picker (uploads directly to Cloudinary)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: p.accent,
                                side: BorderSide(color: p.border),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: (uploadingFlyer || submitting)
                                  ? null
                                  : pickFlyer,
                              icon: uploadingFlyer
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: p.accent,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.add_photo_alternate_rounded),
                              label: Text(
                                uploadingFlyer
                                    ? 'Uploading Flyer to Cloudinary...'
                                    : (attachedImage == null ||
                                            attachedImage!.trim().isEmpty
                                        ? 'Attach Event Flyer / Poster (Optional)'
                                        : 'Change Attached Flyer / Poster'),
                              ),
                            ),
                            if (attachedImage != null &&
                                attachedImage!.trim().isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: FullScreenGalleryViewer.buildImage(
                                      attachedImage!,
                                      width: double.infinity,
                                      height: 170,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  if (!uploadingFlyer && !submitting)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: CircleAvatar(
                                        radius: 16,
                                        backgroundColor: Colors.black87,
                                        child: IconButton(
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(Icons.close,
                                              size: 16, color: Colors.white),
                                          onPressed: () => setSheetState(
                                              () => attachedImage = null),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: eventDateCtrl,
                              readOnly: true,
                              style: TextStyle(color: p.textPrimary),
                              decoration: InputDecoration(
                                labelText: 'Event Date (Optional)',
                                hintText:
                                    'Tap to pick date if this is an event',
                                hintStyle: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 12.5,
                                ),
                                labelStyle: TextStyle(color: p.textSecondary),
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.all(8.0),
                                  child: EleesaColoredIcon(
                                    Icons.event_rounded,
                                    color: EleesaIconColors.amber,
                                    size: 28,
                                    iconSize: 15,
                                    borderRadius: 8,
                                  ),
                                ),
                                suffixIcon: eventDateCtrl.text.isNotEmpty
                                    ? IconButton(
                                        icon: Icon(
                                          Icons.clear,
                                          color: p.textSecondary,
                                          size: 18,
                                        ),
                                        onPressed: () => setSheetState(
                                          () => eventDateCtrl.clear(),
                                        ),
                                      )
                                    : null,
                                enabledBorder: OutlineInputBorder(
                                  borderSide: BorderSide(color: p.border),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderSide:
                                      BorderSide(color: p.accent, width: 1.5),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.now(),
                                  firstDate: DateTime(2025),
                                  lastDate: DateTime(2030),
                                );
                                if (picked != null) {
                                  final formatted =
                                      '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                                  setSheetState(
                                    () => eventDateCtrl.text = formatted,
                                  );
                                }
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: contentCtrl,
                              maxLines: 4,
                              style: TextStyle(color: p.textPrimary),
                              decoration: InputDecoration(
                                labelText: 'Announcement Details',
                                alignLabelWithHint: true,
                                labelStyle: TextStyle(color: p.textSecondary),
                                enabledBorder: OutlineInputBorder(
                                  borderSide: BorderSide(color: p.border),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderSide:
                                      BorderSide(color: p.accent, width: 1.5),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().length < 10)
                                      ? 'Please enter at least 10 characters'
                                      : null,
                            ),
                            const SizedBox(height: 18),
                            ElectricGlassButton(
                              isPrimary: true,
                              isLoading: submitting || uploadingFlyer,
                              icon: isEditing
                                  ? Icons.save_rounded
                                  : Icons.send_rounded,
                              label: uploadingFlyer
                                  ? 'Uploading Flyer...'
                                  : (isEditing
                                      ? 'Save Notice Changes'
                                      : 'Publish Notice to Grid'),
                              accentColor: p.accent,
                              textColor: p.textPrimary,
                              surfaceColor: p.surface,
                              onPressed: () async {
                                if (submitting || uploadingFlyer) return;
                                if (!formKey.currentState!.validate()) return;
                                setSheetState(() => submitting = true);
                                try {
                                  if (isEditing) {
                                    final updated =
                                        await _apiService.updateNotice(
                                      noticeId: existing.id,
                                      title: titleCtrl.text,
                                      content: contentCtrl.text,
                                      category: chosenCategory,
                                      userEmail: widget.userEmail,
                                      userRole: widget.userRole,
                                      eventDate: eventDateCtrl.text,
                                      imageUrl: attachedImage,
                                    );
                                    if (!mounted) return;
                                    setState(() {
                                      final idx = _notices.indexWhere(
                                          (n) => n.id == existing.id);
                                      if (idx != -1) _notices[idx] = updated;
                                    });
                                    Navigator.pop(sheetContext);
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text('Notice updated!'),
                                      ),
                                    );
                                  } else {
                                    final created =
                                        await _apiService.createNotice(
                                      title: titleCtrl.text,
                                      content: contentCtrl.text,
                                      category: chosenCategory,
                                      authorName: widget.userName,
                                      authorRole: widget.userRole,
                                      authorEmail: widget.userEmail,
                                      eventDate: eventDateCtrl.text,
                                      targetAudience: chosenAudience,
                                      imageUrl: attachedImage,
                                    );

                                    if (!mounted) return;
                                    setState(() {
                                      _notices.insert(0, created);
                                    });
                                    Navigator.pop(sheetContext);
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Notice published & push notification sent!',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() => submitting = false);
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        e
                                            .toString()
                                            .replaceFirst('Exception: ', ''),
                                      ),
                                      backgroundColor: Colors.red.shade700,
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(
          widget.userRole == 'visitor' ? 'student' : widget.userRole,
        );

        final filteredNotices = _selectedCategory == 'All'
            ? _notices
            : _notices
                .where(
                  (n) => n.category
                      .toLowerCase()
                      .contains(_selectedCategory.toLowerCase()),
                )
                .toList();

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: widget.embedded
              ? null
              : AppBar(
                  backgroundColor: p.surface,
                  foregroundColor: p.textPrimary,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Department Notices & Events',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: p.textPrimary,
                        ),
                      ),
                      Text(
                        _canPublish
                            ? 'EXECUTIVE / STAFF BROADCAST MODE'
                            : 'LIVE ELEESA & IEEE/GhIE FEED',
                        style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.0,
                          fontWeight: FontWeight.w800,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _loadNotices,
                        child: EleesaColoredIcon(
                          Icons.refresh_rounded,
                          color: p.accent,
                          secondaryColor:
                              const Color.fromARGB(255, 18, 177, 124),
                          size: 34,
                          iconSize: 17,
                        ),
                      ),
                    ),
                  ],
                ),
          floatingActionButton: _canPublish
              ? FloatingActionButton.extended(
                  backgroundColor: p.accent,
                  foregroundColor: const Color(0xFF061018),
                  icon: const Icon(Icons.add_alert_rounded),
                  label: const Text(
                    'Post Notice',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _openComposerSheet(p),
                )
              : null,
          body: Column(
            children: [
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final cat = _categories[idx];
                    final selected = _selectedCategory == cat;
                    final (_, catColor) = cat == 'All'
                        ? (Icons.bolt_rounded, p.accent)
                        : _categoryVisuals(cat);
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      selectedColor: catColor.withValues(alpha: 0.22),
                      backgroundColor: p.surface,
                      side: BorderSide(
                        color: selected ? catColor : p.border,
                      ),
                      labelStyle: TextStyle(
                        color: selected ? catColor : p.textSecondary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    );
                  },
                ),
              ),
              Expanded(
                child: _buildFeedBody(p, filteredNotices),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeedBody(EleesaPalette p, List<Announcement> items) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: p.accent),
            const SizedBox(height: 12),
            Text(
              'Syncing notices from ELEESA Grid...',
              style: TextStyle(color: p.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EleesaColoredIcon(
                Icons.cloud_off_rounded,
                color: EleesaIconColors.coral,
                secondaryColor: EleesaIconColors.amber,
                size: 56,
                iconSize: 28,
                borderRadius: 16,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textPrimary, fontSize: 14),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: const Color(0xFF061018),
                ),
                onPressed: _loadNotices,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry Connection'),
              ),
            ],
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EleesaColoredIcon(
              Icons.campaign_rounded,
              color: p.accent,
              secondaryColor: EleesaIconColors.violet,
              size: 52,
              iconSize: 26,
            ),
            const SizedBox(height: 10),
            Text(
              'No notices found in this category.',
              style: TextStyle(color: p.textSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadNotices,
      color: p.accent,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
        itemCount: items.length,
        itemBuilder: (context, idx) {
          final notice = items[idx];
          final busy = _rsvpBusyIds.contains(notice.id);
          final (catIcon, badgeColor) = _categoryVisuals(notice.category);
          final hasFlyer =
              notice.imageUrl != null && notice.imageUrl!.trim().isNotEmpty;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: notice.isAttending
                          ? p.accent.withValues(alpha: 0.65)
                          : p.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          EleesaColoredIcon(
                            catIcon,
                            color: badgeColor,
                            size: 34,
                            iconSize: 17,
                            borderRadius: 10,
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              notice.category.toUpperCase(),
                              style: TextStyle(
                                color: badgeColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (notice.eventDate != null &&
                              notice.eventDate!.trim().isNotEmpty)
                            Row(
                              children: [
                                const Icon(
                                  Icons.event_available_rounded,
                                  size: 14,
                                  color: EleesaIconColors.amber,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  notice.eventDate!,
                                  style: const TextStyle(
                                    color: EleesaIconColors.amber,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ContentOwnerActions(
                            canManage: _canModifyNotice(notice),
                            iconColor: p.textSecondary,
                            itemLabel: 'notice',
                            onEdit: () =>
                                _openComposerSheet(p, existing: notice),
                            onDelete: () => _handleDeleteNotice(notice),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        notice.title,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        notice.content,
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                      if (hasFlyer) ...[
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => FullScreenGalleryViewer.open(
                            context,
                            [notice.imageUrl!],
                            title: notice.title,
                          ),
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: FullScreenGalleryViewer.buildImage(
                                  notice.imageUrl!,
                                  width: double.infinity,
                                  height: 230,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Container(
                                margin: const EdgeInsets.all(8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.fullscreen_rounded,
                                        size: 15, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      'Tap to view flyer',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Divider(color: p.border, height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Posted by ${notice.authorName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: busy ? null : () => _handleRsvpTap(notice),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: notice.isAttending
                                    ? p.accent
                                    : p.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: p.accent.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    notice.isAttending
                                        ? Icons.check_circle_rounded
                                        : Icons.how_to_reg_rounded,
                                    size: 15,
                                    color: notice.isAttending
                                        ? const Color(0xFF061018)
                                        : p.accent,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    notice.isAttending
                                        ? 'Attending \u2022 ${notice.rsvpCount}'
                                        : 'RSVP \u2022 ${notice.rsvpCount}',
                                    style: TextStyle(
                                      color: notice.isAttending
                                          ? const Color(0xFF061018)
                                          : p.accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}