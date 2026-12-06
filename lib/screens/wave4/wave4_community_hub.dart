import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../services/cloudinary_upload_service.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/full_screen_gallery_viewer.dart';
import '../../widgets/content_owner_actions.dart';

typedef JsonMap = Map<String, dynamic>;

class Wave4CommunityHub extends StatefulWidget {
  final int initialTabIndex;
  final bool embeddedInBottomNav;
  final String userRole;
  final String userName;
  final String userLevel;
  final Color accentColor;

  const Wave4CommunityHub({
    super.key,
    this.initialTabIndex = 0,
    this.embeddedInBottomNav = false,
    this.userRole = 'student',
    this.userName = 'Maxwell Amoah',
    this.userLevel = '300',
    this.accentColor = const Color(0xFF00E5FF),
  });

  @override
  State<Wave4CommunityHub> createState() => _Wave4CommunityHubState();
}

class _Wave4CommunityHubState extends State<Wave4CommunityHub>
    with SingleTickerProviderStateMixin {
  static const String _baseUrl = 'https://eleesa-backend.onrender.com';

  late TabController _tabController;
  bool _loading = true;
  String? _error;

  String _selectedCohort = 'ALL';
  String _peopleQuery = '';

  String _selectedCategory = 'All';
  String _marketQuery = '';

  List<JsonMap> _people = [];
  List<JsonMap> _storeItems = [];

  static const List<String> _storeCategories = [
    'All',
    'Lab & Circuit Kits',
    'Calculators',
    'Textbooks',
    'Safety & Apparel',
    'Student Services',
  ];

  bool get _isHod {
    final r = widget.userRole.toLowerCase().trim();
    return r == 'hod' || r == 'hod_admin' || r == 'hodadmin';
  }

  bool _canModifyStoreItem(JsonMap item) {
    if (_isHod) return true;
    final seller = (item['seller_name'] ?? '').toString().toLowerCase().trim();
    return seller.isNotEmpty &&
        seller == widget.userName.toLowerCase().trim();
  }

  List<String> _extractItemImages(JsonMap item) {
    final urls = <String>[];
    final rawList = item['image_urls'];
    if (rawList is List) {
      for (final u in rawList) {
        final s = u?.toString().trim() ?? '';
        if (s.isNotEmpty && !s.startsWith('preset:')) urls.add(s);
      }
    } else if (rawList is String && rawList.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(rawList);
        if (decoded is List) {
          for (final u in decoded) {
            final s = u?.toString().trim() ?? '';
            if (s.isNotEmpty && !s.startsWith('preset:')) urls.add(s);
          }
        }
      } catch (_) {}
    }
    if (urls.isEmpty) {
      final fallback =
          '${item['image_data'] ?? item['image_url'] ?? ''}'.trim();
      if (fallback.isNotEmpty && !fallback.startsWith('preset:')) {
        urls.add(fallback);
      }
    }
    return urls.take(3).toList();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadCommunityData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<JsonMap> _extractList(dynamic decoded, List<String> keys) {
    if (decoded is List) {
      return decoded.whereType().map((e) => JsonMap.from(e)).toList();
    }
    if (decoded is Map) {
      for (final k in keys) {
        final val = decoded[k];
        if (val is List) {
          return val.whereType().map((e) => JsonMap.from(e)).toList();
        }
      }
    }
    return <JsonMap>[];
  }

  Future<void> _loadCommunityData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final responses = await Future.wait([
        http.get(Uri.parse('$_baseUrl/api/wave4/people')),
        http.get(Uri.parse('$_baseUrl/api/wave4/store')),
      ]);

      if (responses[0].statusCode >= 400 && responses[1].statusCode >= 400) {
        throw Exception(
          'Community Grid returned ${responses[0].statusCode}/${responses[1].statusCode}',
        );
      }

      final peopleRaw = responses[0].statusCode < 400
          ? jsonDecode(responses[0].body)
          : <String, dynamic>{};
      final storeRaw = responses[1].statusCode < 400
          ? jsonDecode(responses[1].body)
          : <String, dynamic>{};

      if (!mounted) return;
      setState(() {
        _people = _extractList(
          peopleRaw,
          const ['people', 'students', 'profiles', 'directory', 'users'],
        );
        _storeItems = _extractList(
          storeRaw,
          const ['items', 'store', 'store_items', 'listings'],
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Community sync delayed: $e';
        _loading = false;
      });
    }
  }

  Future<void> _deleteStoreItem(JsonMap item) async {
    final id = item['id'];
    if (id == null) return;
    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/api/wave4/store/$id'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'seller_name': widget.userName,
          'user_role': widget.userRole,
        }),
      );
      if (res.statusCode >= 400) {
        throw Exception('Server returned ${res.statusCode}');
      }
      _showSnack('Listing deleted.');
      await _loadCommunityData();
    } catch (e) {
      _showSnack('Could not delete listing: $e', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? const Color(0xFFDC2626)
            : (eleesaTheme.isDark
                ? const Color(0xFF1E293B)
                : const Color(0xFF0F172A)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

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

  Uint8List? _decodeBase64Image(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.startsWith('preset:')) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return null;
    }
    try {
      final b64 = trimmed.contains(',') ? trimmed.split(',').last : trimmed;
      return base64Decode(b64.replaceAll(RegExp(r'\s+'), ''));
    } catch (_) {
      return null;
    }
  }

  Widget _buildProductImage(
    String rawImage,
    IconData fallbackIcon,
    Color catColor,
    EleesaPalette p,
  ) {
    final trimmed = rawImage.trim();
    final bytes = _decodeBase64Image(trimmed);
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) =>
            _productFallbackBanner(fallbackIcon, catColor, p),
      );
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        _optimizeCloudinaryUrl(trimmed),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) =>
            _productFallbackBanner(fallbackIcon, catColor, p),
      );
    }
    return _productFallbackBanner(fallbackIcon, catColor, p);
  }

  Widget _productFallbackBanner(
    IconData icon,
    Color color,
    EleesaPalette p,
  ) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.24),
            p.canvas,
          ],
        ),
      ),
      child: Center(
        child: EleesaColoredIcon(
          icon,
          color: color,
          size: 48,
          iconSize: 24,
          borderRadius: 14,
        ),
      ),
    );
  }

  Widget _buildSocialAvatar(
    JsonMap person,
    String name,
    Color badgeColor, {
    double radius = 24,
    bool allowFullScreen = true,
  }) {
    final raw = '${person['avatar_data'] ?? person['avatar_url'] ?? ''}'.trim();
    final bytes = _decodeBase64Image(raw);
    ImageProvider? provider;
    String? optimizedNetworkUrl;

    if (bytes != null) {
      provider = MemoryImage(bytes);
    } else if (raw.startsWith('http://') || raw.startsWith('https://')) {
      optimizedNetworkUrl = _optimizeCloudinaryUrl(raw);
      provider = NetworkImage(optimizedNetworkUrl);
    }

    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'E';
    final avatarWidget = Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: badgeColor, width: 1.6),
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: badgeColor.withValues(alpha: 0.18),
        backgroundImage: provider,
        child: provider == null
            ? Text(
                initial,
                style: TextStyle(
                  color: badgeColor,
                  fontWeight: FontWeight.w800,
                  fontSize: radius * 0.78,
                ),
              )
            : null,
      ),
    );

    if (!allowFullScreen || provider == null) return avatarWidget;

    final fullSrc = optimizedNetworkUrl ??
        (raw.startsWith('data:image') ? raw : 'data:image/jpeg;base64,$raw');

    return GestureDetector(
      onTap: () => FullScreenGalleryViewer.open(
        context,
        [fullSrc],
        title: name,
      ),
      child: avatarWidget,
    );
  }

  (IconData, Color) _storeCategoryVisuals(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('calculator')) {
      return (Icons.calculate_rounded, EleesaIconColors.cyan);
    }
    if (lower.contains('lab') || lower.contains('circuit')) {
      return (Icons.memory_rounded, EleesaIconColors.violet);
    }
    if (lower.contains('textbook') || lower.contains('book')) {
      return (Icons.menu_book_rounded, EleesaIconColors.amber);
    }
    if (lower.contains('safety') || lower.contains('apparel')) {
      return (Icons.health_and_safety_rounded, EleesaIconColors.coral);
    }
    if (lower.contains('service')) {
      return (Icons.handyman_rounded, EleesaIconColors.blue);
    }
    return (Icons.storefront_rounded, EleesaIconColors.emerald);
  }

  Color _cohortColor(String role, String level) {
    final r = role.toLowerCase();
    if (r == 'hod_admin' || r == 'hodadmin' || r == 'hod') {
      return EleesaIconColors.emerald;
    }
    if (r == 'lecturer') return EleesaIconColors.amber;
    if (r == 'executive') return EleesaIconColors.violet;
    switch (level.trim()) {
      case '100':
        return EleesaIconColors.cyan;
      case '200':
        return EleesaIconColors.blue;
      case '300':
        return EleesaIconColors.teal;
      case '400':
        return EleesaIconColors.orange;
      default:
        return EleesaIconColors.cyan;
    }
  }

  String _roleLabel(String role, String level, String title) {
    final r = role.toLowerCase();
    if (r == 'hod_admin' || r == 'hodadmin' || r == 'hod') {
      return 'HOD \u2022 FACULTY';
    }
    if (r == 'lecturer') {
      return title.isNotEmpty ? title.toUpperCase() : 'LECTURER';
    }
    if (r == 'executive') return 'EXEC \u2022 LVL $level';
    return 'LVL $level';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(widget.userRole);
        final accent = p.accent;
        final emerald =
            p.isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
        final coral =
            p.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
        final isMarketTab = _tabController.index == 1;

        final tabBar = TabBar(
          controller: _tabController,
          indicatorColor: isMarketTab ? emerald : accent,
          indicatorWeight: 3,
          labelColor: isMarketTab ? emerald : accent,
          unselectedLabelColor: p.textSecondary,
          labelStyle:
              const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
          tabs: const [
            Tab(
              icon: Icon(Icons.groups_rounded, size: 18),
              text: 'Know Your People',
            ),
            Tab(
              icon: Icon(Icons.storefront_rounded, size: 18),
              text: 'ELEESA Market',
            ),
          ],
        );

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: widget.embeddedInBottomNav
              ? null
              : AppBar(
                  backgroundColor: p.surface,
                  foregroundColor: p.textPrimary,
                  elevation: 0,
                  surfaceTintColor: Colors.transparent,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ELEESA Community & Market',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'SOCIAL DIRECTORY & CAMPUS STORE',
                        style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.0,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _loadCommunityData,
                        child: EleesaColoredIcon(
                          Icons.refresh_rounded,
                          color: accent,
                          secondaryColor: emerald,
                          size: 34,
                          iconSize: 17,
                        ),
                      ),
                    ),
                  ],
                  bottom: tabBar,
                ),
          floatingActionButton: isMarketTab
              ? FloatingActionButton.extended(
                  backgroundColor: emerald,
                  foregroundColor: const Color(0xFF061018),
                  elevation: 4,
                  icon: const Icon(Icons.add_a_photo_rounded),
                  label: const Text(
                    'Sell Item',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onPressed: () => _openSellItemDialog(p, emerald, accent),
                )
              : null,
          body: Column(
            children: [
              if (widget.embeddedInBottomNav)
                Container(
                  color: p.surface,
                  child: tabBar,
                ),
              Expanded(
                child: _loading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: isMarketTab ? emerald : accent,
                        ),
                      )
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  EleesaColoredIcon(
                                    Icons.cloud_off_rounded,
                                    color: coral,
                                    secondaryColor: EleesaIconColors.amber,
                                    size: 54,
                                    iconSize: 28,
                                    borderRadius: 16,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: accent,
                                      foregroundColor: const Color(0xFF061018),
                                    ),
                                    onPressed: _loadCommunityData,
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Retry Sync',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              _buildPeopleTab(p, accent, emerald),
                              _buildMarketTab(p, accent, emerald),
                            ],
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================== 1. KNOW YOUR PEOPLE (SOCIAL DIRECTORY) ====================
  Widget _buildPeopleTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
  ) {
    final filtered = _people.where((person) {
      final role = '${person['role'] ?? 'student'}'.trim().toLowerCase();
      final lvl = '${person['level'] ?? '300'}'.trim();
      final isStaff = role == 'lecturer' ||
          role == 'hod_admin' ||
          role == 'hodadmin' ||
          role == 'hod';

      if (_selectedCohort == 'STAFF') {
        if (!isStaff) return false;
      } else if (_selectedCohort != 'ALL') {
        if (isStaff || lvl != _selectedCohort) return false;
      }

      if (_peopleQuery.trim().isEmpty) return true;
      final q = _peopleQuery.toLowerCase();
      final name =
          '${person['full_name'] ?? person['name'] ?? ''}'.toLowerCase();
      final spec = '${person['specialization'] ?? ''}'.toLowerCase();
      final hostel = '${person['hostel'] ?? ''}'.toLowerCase();
      return name.contains(q) || spec.contains(q) || hostel.contains(q);
    }).toList();

    const cohortTabs = ['ALL', '100', '200', '300', '400', 'STAFF'];

    return RefreshIndicator(
      onRefresh: _loadCommunityData,
      color: accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: cohortTabs.map((tab) {
                final selected = _selectedCohort == tab;
                final label = tab == 'ALL'
                    ? 'Everyone (${_people.length})'
                    : (tab == 'STAFF' ? 'Faculty & HoD' : 'Level $tab');
                final chipColor = tab == 'ALL'
                    ? accent
                    : (tab == 'STAFF'
                        ? EleesaIconColors.amber
                        : _cohortColor('student', tab));

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    selectedColor: chipColor.withValues(alpha: 0.22),
                    backgroundColor: p.surface,
                    side: BorderSide(color: selected ? chipColor : p.border),
                    labelStyle: TextStyle(
                      color: selected ? chipColor : p.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _selectedCohort = tab),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            style: TextStyle(color: p.textPrimary, fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'Search students, executives, lecturers, or HoD...',
              hintStyle: TextStyle(color: p.textSecondary, fontSize: 13),
              prefixIcon: Padding(
                padding: const EdgeInsets.all(8.0),
                child: EleesaColoredIcon(
                  Icons.person_search_rounded,
                  color: accent,
                  size: 30,
                  iconSize: 16,
                  borderRadius: 8,
                ),
              ),
              filled: true,
              fillColor: p.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: accent, width: 1.5),
              ),
            ),
            onChanged: (v) => setState(() => _peopleQuery = v),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            _emptyStateCard(
              p: p,
              icon: Icons.groups_rounded,
              color: accent,
              title: 'No Profiles Matched',
              subtitle:
                  'Try switching cohort filters or clearing your search query.',
            )
          else
            ...filtered.map((person) {
              final name =
                  '${person['full_name'] ?? person['name'] ?? 'ELEESA Member'}'
                      .trim();
              final role = '${person['role'] ?? 'student'}'.trim();
              final lvl = '${person['level'] ?? '300'}'.trim();
              final title = '${person['academic_title'] ?? ''}'.trim();
              final spec =
                  '${person['specialization'] ?? 'Electrical & Electronic Engineering'}'
                      .trim();
              final hostel =
                  '${person['hostel'] ?? 'UMaT Tarkwa Campus'}'.trim();
              final badgeColor = _cohortColor(role, lvl);

              return GestureDetector(
                onTap: () =>
                    _openMemberProfileSheet(p, person, badgeColor, emerald),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      _buildSocialAvatar(person, name, badgeColor, radius: 25),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _pillBadge(
                                  _roleLabel(role, lvl, title),
                                  badgeColor,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              spec,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  size: 14,
                                  color: EleesaIconColors.coral,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    hostel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textSecondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  'View Profile \u2192',
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  void _openMemberProfileSheet(
    EleesaPalette p,
    JsonMap person,
    Color badgeColor,
    Color emerald,
  ) {
    final name =
        '${person['full_name'] ?? person['name'] ?? 'ELEESA Member'}'.trim();
    final role = '${person['role'] ?? 'student'}'.trim();
    final lvl = '${person['level'] ?? '300'}'.trim();
    final title = '${person['academic_title'] ?? ''}'.trim();
    final spec =
        '${person['specialization'] ?? 'Electrical & Electronic Engineering'}'
            .trim();
    final hostel = '${person['hostel'] ?? 'UMaT Tarkwa Campus'}'.trim();
    final email = '${person['email'] ?? ''}'.trim();
    final phone = '${person['phone'] ?? ''}'.trim();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: p.textSecondary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 16),
            _buildSocialAvatar(person, name, badgeColor, radius: 48),
            const SizedBox(height: 6),
            Text(
              'Tap photo to zoom',
              style: TextStyle(color: p.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            _pillBadge(_roleLabel(role, lvl, title), badgeColor),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.canvas,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  _profileDetailRow(p, 'Specialization', spec),
                  _profileDetailRow(p, 'Campus / Office', hostel),
                  if (email.isNotEmpty) _profileDetailRow(p, 'Email', email),
                  if (phone.isNotEmpty) _profileDetailRow(p, 'Phone', phone),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (phone.isNotEmpty || email.isNotEmpty)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: emerald,
                    foregroundColor: const Color(0xFF061018),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final contact = phone.isNotEmpty ? phone : email;
                    await Clipboard.setData(ClipboardData(text: contact));
                    if (ctx.mounted) Navigator.pop(ctx);
                    _showSnack('Copied $name\'s contact: $contact');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(
                    phone.isNotEmpty
                        ? 'Copy Phone / WhatsApp ($phone)'
                        : 'Copy Email ($email)',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _profileDetailRow(EleesaPalette p, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: p.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: p.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 2. ELEESA MARKET (UP TO 3 PHOTOS + CLOUDINARY UPLOAD) ====================
  Widget _buildMarketTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
  ) {
    final filtered = _storeItems.where((item) {
      final cat = '${item['category'] ?? ''}'.trim();
      if (_selectedCategory != 'All' &&
          !cat.toLowerCase().contains(_selectedCategory.toLowerCase())) {
        return false;
      }
      if (_marketQuery.trim().isEmpty) return true;
      final q = _marketQuery.toLowerCase();
      final title = '${item['title'] ?? ''}'.toLowerCase();
      final desc = '${item['description'] ?? ''}'.toLowerCase();
      final loc = '${item['location'] ?? ''}'.toLowerCase();
      return title.contains(q) || desc.contains(q) || loc.contains(q);
    }).toList();

    final screenWidth = MediaQuery.of(context).size.width;
    final crossAxisCount = screenWidth >= 900 ? 4 : (screenWidth >= 600 ? 3 : 2);

    return RefreshIndicator(
      onRefresh: _loadCommunityData,
      color: emerald,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: emerald.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const EleesaColoredIcon(
                  Icons.storefront_rounded,
                  color: EleesaIconColors.emerald,
                  secondaryColor: EleesaIconColors.cyan,
                  size: 38,
                  iconSize: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ELEESA Online Shop',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Upload up to 3 photos of calculators, ESP32 kits, books & lab gear',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: emerald,
                    foregroundColor: const Color(0xFF061018),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _openSellItemDialog(p, emerald, accent),
                  icon: const Icon(Icons.add_a_photo_rounded, size: 16),
                  label: const Text(
                    'Sell',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _storeCategories.map((cat) {
                final selected = _selectedCategory == cat;
                final (_, catColor) = cat == 'All'
                    ? (Icons.storefront_rounded, emerald)
                    : _storeCategoryVisuals(cat);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    selectedColor: catColor.withValues(alpha: 0.22),
                    backgroundColor: p.surface,
                    side: BorderSide(color: selected ? catColor : p.border),
                    labelStyle: TextStyle(
                      color: selected ? catColor : p.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            style: TextStyle(color: p.textPrimary, fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'Search Arduino kits, Casio fx-991EX, textbooks...',
              hintStyle: TextStyle(color: p.textSecondary, fontSize: 13),
              prefixIcon: Padding(
                padding: const EdgeInsets.all(8.0),
                child: EleesaColoredIcon(
                  Icons.search_rounded,
                  color: emerald,
                  size: 30,
                  iconSize: 16,
                  borderRadius: 8,
                ),
              ),
              filled: true,
              fillColor: p.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: emerald, width: 1.5),
              ),
            ),
            onChanged: (v) => setState(() => _marketQuery = v),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            _emptyStateCard(
              p: p,
              icon: Icons.storefront_rounded,
              color: emerald,
              title: 'No Shop Listings Yet',
              subtitle:
                  'Tap "Sell Item" to upload up to 3 photos of your engineering gear.',
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filtered.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              itemBuilder: (context, idx) {
                final item = filtered[idx];
                final cat =
                    '${item['category'] ?? 'Lab & Circuit Kits'}'.trim();
                final (catIcon, catColor) = _storeCategoryVisuals(cat);
                final price = '${item['price_ghs'] ?? '0'}';
                final condition = '${item['condition'] ?? 'Neatly Used'}';
                final location = '${item['location'] ?? 'Tarkwa Campus'}';
                final images = _extractItemImages(item);
                final primaryImg = images.isNotEmpty ? images.first : '';

                return GestureDetector(
                  onTap: () => _openProductDetailSheet(
                    p,
                    item,
                    catIcon,
                    catColor,
                    emerald,
                    accent,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _buildProductImage(
                                  primaryImg, catIcon, catColor, p),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    condition,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              if (images.length > 1)
                                Positioned(
                                  bottom: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.photo_library_rounded,
                                            size: 11, color: Colors.white),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${images.length}/3',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'GHS $price',
                                        style: TextStyle(
                                          color: emerald,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    ContentOwnerActions(
                                      canManage: _canModifyStoreItem(item),
                                      iconColor: p.textSecondary,
                                      itemLabel: 'store item',
                                      onEdit: () => _openSellItemDialog(
                                        p,
                                        emerald,
                                        accent,
                                        existing: item,
                                      ),
                                      onDelete: () => _deleteStoreItem(item),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${item['title'] ?? 'Engineering Item'}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on_rounded,
                                      size: 12,
                                      color: EleesaIconColors.coral,
                                    ),
                                    const SizedBox(width: 3),
                                    Expanded(
                                      child: Text(
                                        location,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.textSecondary,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  void _openProductDetailSheet(
    EleesaPalette p,
    JsonMap item,
    IconData catIcon,
    Color catColor,
    Color emerald,
    Color accent,
  ) {
    final price = '${item['price_ghs'] ?? '0'}';
    final condition = '${item['condition'] ?? 'Neatly Used'}';
    final location = '${item['location'] ?? 'Tarkwa Campus'}';
    final sellerName = '${item['seller_name'] ?? 'ELEESA Student'}';
    final sellerContact = '${item['seller_contact'] ?? ''}'.trim();
    final sellerLevel = '${item['seller_level'] ?? '300'}';
    final title = '${item['title'] ?? 'Engineering Item'}';
    final images = _extractItemImages(item);
    final galleryImages = images
        .map((img) => img.startsWith('http://') || img.startsWith('https://')
            ? _optimizeCloudinaryUrl(img)
            : img)
        .toList();
    final canModify = _canModifyStoreItem(item);
    int activeSlide = 0;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.textSecondary.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 240,
                    width: double.infinity,
                    child: images.isEmpty
                        ? _productFallbackBanner(catIcon, catColor, p)
                        : Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              PageView.builder(
                                itemCount: images.length,
                                onPageChanged: (idx) =>
                                    setSheetState(() => activeSlide = idx),
                                itemBuilder: (_, index) => GestureDetector(
                                  onTap: () => FullScreenGalleryViewer.open(
                                    context,
                                    galleryImages,
                                    initialIndex: index,
                                    title: title,
                                  ),
                                  child: _buildProductImage(
                                    images[index],
                                    catIcon,
                                    catColor,
                                    p,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: GestureDetector(
                                  onTap: () => FullScreenGalleryViewer.open(
                                    context,
                                    galleryImages,
                                    initialIndex: activeSlide,
                                    title: title,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.fullscreen_rounded,
                                            size: 15, color: Colors.white),
                                        SizedBox(width: 4),
                                        Text(
                                          'Full Screen',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (images.length > 1)
                                Positioned(
                                  bottom: 10,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: List.generate(images.length, (i) {
                                      return Container(
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 3),
                                        width: activeSlide == i ? 16 : 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: activeSlide == i
                                              ? emerald
                                              : Colors.white60,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                      );
                                    }),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _pillBadge('${item['category'] ?? 'Market'}', catColor),
                    const SizedBox(width: 8),
                    _pillBadge(condition, EleesaIconColors.amber),
                    const Spacer(),
                    Text(
                      'GHS $price',
                      style: TextStyle(
                        color: emerald,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if ('${item['description'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${item['description']}',
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      const EleesaColoredIcon(
                        Icons.person_pin_rounded,
                        color: EleesaIconColors.cyan,
                        size: 38,
                        iconSize: 19,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$sellerName (Level $sellerLevel)',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              'Pickup: $location',
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (sellerContact.isNotEmpty)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: emerald,
                      foregroundColor: const Color(0xFF061018),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      await Clipboard.setData(
                          ClipboardData(text: sellerContact));
                      if (ctx.mounted) Navigator.pop(ctx);
                      _showSnack(
                        'Copied seller contact ($sellerName): $sellerContact',
                      );
                    },
                    icon: const Icon(Icons.call_rounded, size: 18),
                    label: Text(
                      'Call / WhatsApp Seller ($sellerContact)',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                if (canModify) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openSellItemDialog(
                              p,
                              emerald,
                              accent,
                              existing: item,
                            );
                          },
                          icon: Icon(Icons.edit_outlined, color: accent),
                          label: Text('Edit Listing',
                              style: TextStyle(color: accent)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                          ),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _deleteStoreItem(item);
                          },
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Delete'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSellItemDialog(
    EleesaPalette p,
    Color emerald,
    Color accent, {
    JsonMap? existing,
  }) {
    final isEditing = existing != null;
    final titleCtrl = TextEditingController(
      text: (existing?['title'] ?? '').toString(),
    );
    final priceCtrl = TextEditingController(
      text: (existing?['price_ghs'] ?? '').toString(),
    );
    final locationCtrl = TextEditingController(
      text: (existing?['location'] ?? 'Tarkwa Campus').toString(),
    );
    final contactCtrl = TextEditingController(
      text: (existing?['seller_contact'] ?? '').toString(),
    );
    final descCtrl = TextEditingController(
      text: (existing?['description'] ?? '').toString(),
    );
    final validCategories = _storeCategories.where((c) => c != 'All').toList();
    String category = (existing?['category'] ?? '').toString();
    if (!validCategories.contains(category)) {
      category = validCategories.isNotEmpty
          ? validCategories.first
          : 'Lab & Circuit Kits';
    }
    String condition = (existing?['condition'] ?? 'Neatly Used').toString();
    final List<String> photoUrls =
        existing != null ? _extractItemImages(existing) : <String>[];
    bool uploadingPhotos = false;
    bool submitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.border),
          ),
          title: Row(
            children: [
              EleesaColoredIcon(
                isEditing ? Icons.edit_rounded : Icons.add_a_photo_rounded,
                color: emerald,
                secondaryColor: accent,
                size: 36,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isEditing ? 'Edit Shop Listing' : 'Sell on ELEESA Shop',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (photoUrls.isNotEmpty) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: List.generate(photoUrls.length, (idx) {
                        return Padding(
                          padding: EdgeInsets.only(
                            right: idx == photoUrls.length - 1 ? 0 : 8,
                          ),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 92,
                                  height: 92,
                                  child: FullScreenGalleryViewer.buildImage(
                                    photoUrls[idx],
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              if (!uploadingPhotos && !submitting)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () => setDialogState(
                                      () => photoUrls.removeAt(idx),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(
                                        color: Colors.black87,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.close,
                                          size: 14, color: Colors.white),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (photoUrls.length < 3)
                  GestureDetector(
                    onTap: (submitting || uploadingPhotos)
                        ? null
                        : () async {
                            try {
                              final files = await FilePicker.pickFiles(
                                type: FileType.image,
                            
                              );
                              if (files.isEmpty) return;

                              final remaining = 3 - photoUrls.length;
                              final selectedFiles =
                                  files.take(remaining).toList();

                              setDialogState(() => uploadingPhotos = true);

                              for (final file in selectedFiles) {
                                final bytes = await file.readAsBytes();
                                if (bytes.isEmpty) continue;
                                if (bytes.lengthInBytes > 8 * 1024 * 1024) {
                                  _showSnack(
                                    'Skipped "${file.name}" (over 8 MB limit).',
                                    isError: true,
                                  );
                                  continue;
                                }
                                final secureUrl =
                                    await CloudinaryUploadService.uploadBytes(
                                  bytes,
                                  filename: file.name.isNotEmpty
                                      ? file.name
                                      : 'eleesa_market.jpg',
                                  folder: 'eleesa_market',
                                );
                                photoUrls.add(secureUrl);
                                if (ctx.mounted) setDialogState(() {});
                              }
                            } catch (e) {
                              _showSnack(
                                'Photo upload failed: $e',
                                isError: true,
                              );
                            } finally {
                              if (ctx.mounted) {
                                setDialogState(() => uploadingPhotos = false);
                              }
                            }
                          },
                    child: Container(
                      height: 86,
                      decoration: BoxDecoration(
                        color: p.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: emerald.withValues(alpha: 0.45),
                          width: 1.3,
                        ),
                      ),
                      child: uploadingPhotos
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: emerald,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Uploading photo to Cloudinary...',
                                  style: TextStyle(
                                    color: emerald,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                EleesaColoredIcon(
                                  Icons.add_photo_alternate_rounded,
                                  color: emerald,
                                  size: 34,
                                  iconSize: 18,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Add Photos (${photoUrls.length}/3 uploaded)',
                                  style: TextStyle(
                                    color: emerald,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                _field(p, titleCtrl, 'Item Title (e.g. ESP32 DevKit + Sensors)'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: p.surface,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _dropdownDeco(p, 'Category'),
                  items: _storeCategories
                      .where((c) => c != 'All')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => category = v ?? category,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: ['Brand New', 'Neatly Used', 'Service']
                          .contains(condition)
                      ? condition
                      : 'Neatly Used',
                  dropdownColor: p.surface,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _dropdownDeco(p, 'Condition'),
                  items: const [
                    'Brand New',
                    'Neatly Used',
                    'Service',
                  ]
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => condition = v ?? condition,
                ),
                _field(
                  p,
                  priceCtrl,
                  'Price in GHS (e.g. 180)',
                  keyboardType: TextInputType.number,
                ),
                _field(p, locationCtrl, 'Hostel / Campus Pickup Location'),
                _field(p, contactCtrl, 'Your Phone / WhatsApp Number'),
                _field(p, descCtrl, 'Item Specs & Condition Notes', maxLines: 3),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: (submitting || uploadingPhotos)
                  ? null
                  : () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: emerald,
                foregroundColor: const Color(0xFF061018),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: (submitting || uploadingPhotos)
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().isEmpty ||
                          contactCtrl.text.trim().isEmpty) {
                        _showSnack(
                          'Enter an item title and contact number.',
                          isError: true,
                        );
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        final payload = {
                          'title': titleCtrl.text.trim(),
                          'category': category,
                          'price_ghs':
                              double.tryParse(priceCtrl.text.trim()) ?? 0,
                          'condition': condition,
                          'location': locationCtrl.text.trim(),
                          'description': descCtrl.text.trim(),
                          'image_data':
                              photoUrls.isNotEmpty ? photoUrls.first : '',
                          'image_urls': photoUrls,
                          'seller_name': widget.userName,
                          'user_name': widget.userName,
                          'seller_contact': contactCtrl.text.trim(),
                          'seller_level': widget.userLevel,
                          'user_role': widget.userRole,
                        };
                        final itemId = existing?['id'] ?? existing?['item_id'];
                        final uri = isEditing
                            ? Uri.parse('$_baseUrl/api/wave4/store/$itemId')
                            : Uri.parse('$_baseUrl/api/wave4/store');
                        final res = isEditing
                            ? await http.put(
                                uri,
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode(payload),
                              )
                            : await http.post(
                                uri,
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode(payload),
                              );
                        if (res.statusCode >= 400) {
                          throw Exception('Server returned ${res.statusCode}');
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        _showSnack(isEditing
                            ? 'Listing updated!'
                            : 'Item listed live in ELEESA Online Shop!');
                        _loadCommunityData();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => submitting = false);
                        }
                        _showSnack(
                          'Could not save listing: $e',
                          isError: true,
                        );
                      }
                    },
              child: Text(
                submitting
                    ? 'Saving...'
                    : (uploadingPhotos
                        ? 'Uploading...'
                        : (isEditing ? 'Save Changes' : 'Publish Item')),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dropdownDeco(EleesaPalette p, String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: p.textSecondary, fontSize: 12.5),
      filled: true,
      fillColor: p.canvas,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.accent, width: 1.5),
      ),
    );
  }

  Widget _field(
    EleesaPalette p,
    TextEditingController ctrl,
    String hint, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        maxLines: maxLines,
        style: TextStyle(color: p.textPrimary, fontSize: 13.5),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: p.textSecondary),
          filled: true,
          fillColor: p.canvas,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: p.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: p.accent, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _pillBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _emptyStateCard({
    required EleesaPalette p,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          EleesaColoredIcon(icon, color: color, size: 50, iconSize: 25),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textSecondary, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}