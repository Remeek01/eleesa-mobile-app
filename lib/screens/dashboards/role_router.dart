import 'dart:convert';
import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/academic_service.dart';
import '../../services/profile_service.dart';
import '../../services/security_service.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/electric_glass_nav.dart';
import '../../widgets/electric_ui.dart';
import '../../widgets/profile_onboarding_dialog.dart';
import '../academic/academic_hub_screen.dart';
import '../academic/department_directory_screen.dart';
import '../announcements_screen.dart';
import '../auth/login_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../wave3/wave3_hub_screen.dart';
import '../wave4/wave4_community_hub.dart';
import '../wave5/wave5_tools_hub.dart';

typedef JsonRow = Map<String, dynamic>;

class RoleBasedDashboard extends StatefulWidget {
  final EleesaUser user;
  const RoleBasedDashboard({super.key, required this.user});

  @override
  State<RoleBasedDashboard> createState() => _RoleBasedDashboardState();
}

class _RoleBasedDashboardState extends State<RoleBasedDashboard> {
  final _profileService = ProfileService();
  final _academicService = AcademicService();
  int _bottomTab = 0;
  int _academicInitialTab = 0;

  JsonRow? _profile;
  List<JsonRow> _todaySchedule = [];
  List<JsonRow> _calendarHighlights = [];
  int _totalCourses = 0;

  JsonRow _studentsByLevel = {
    '100': [],
    '200': [],
    '300': [],
    '400': [],
  };
  Map<String, int> _levelCounts = {
    '100': 0,
    '200': 0,
    '300': 0,
    '400': 0,
    'total': 0,
  };
  List<JsonRow> _staffDirectory = [];
  String _selectedLevelTab = '100';
  String _searchQuery = '';
  bool _loading = true;

  String get _roleKey {
    final r = widget.user.role.name.toLowerCase().trim();
    if (r == 'hod' || r == 'hodadmin' || r == 'hod_admin') return 'hod_admin';
    return r;
  }

  bool get _isStudent => _roleKey == 'student' || _roleKey == 'executive';
  bool get _isHod => _roleKey == 'hod_admin';
  bool get _isStaff => !_isStudent;

  String get _resolvedUserLevel {
    final lvl = (_profile?['level'] ?? '').toString().trim();
    return lvl.isNotEmpty ? lvl : '300';
  }

  int _toInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse('${raw ?? 0}') ?? 0;
  }

  List<JsonRow> _toRowList(dynamic raw) {
    if (raw is List) {
      return raw
          .whereType()
          .map((e) => JsonRow.from(e))
          .toList();
    }
    return <JsonRow>[];
  }

  @override
  void initState() {
    super.initState();
    _initHub();
  }

  Future<void> _initHub() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final res = await _profileService.fetchProfile(widget.user.email);
      final userMap = res['user'] is Map
          ? JsonRow.from(res['user'] as Map)
          : <String, dynamic>{};
      final profMap = res['profile'] is Map
          ? JsonRow.from(res['profile'] as Map)
          : <String, dynamic>{};
      final avatarData = (userMap['avatar_data'] ?? '').toString().trim();
      if (avatarData.isNotEmpty) {
        profMap['avatar_data'] = avatarData;
      }
      final completed = userMap['profile_completed'] == true;
      final rawLevel =
          (profMap['level'] ?? userMap['level'] ?? '').toString().trim();
      final userLevel = rawLevel.isNotEmpty ? rawLevel : '300';

      final ov = await _academicService.fetchOverview(
        email: widget.user.email,
        level: _isStudent ? userLevel : 'ALL',
      );

      if (!mounted) return;
      setState(() {
        _profile = profMap;
        _todaySchedule = _toRowList(ov['schedule']);
        _calendarHighlights = _toRowList(ov['calendar']);
        _totalCourses = _toInt(ov['course_count']);
      });

      if (!completed) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          final saved = await showProfileOnboardingPopup(
            context: context,
            email: widget.user.email,
            initialFullName: widget.user.fullName,
            roleKey: _roleKey,
            isMandatory: true,
          );
          if (saved == true && mounted) {
            _initHub();
          }
        });
      }

      if (_isStaff) {
        final grid =
            await _profileService.fetchStudentsByLevel(widget.user.email);
        final rawLevels = grid['levels'] is Map
            ? JsonRow.from(grid['levels'] as Map)
            : <String, dynamic>{};
        final rawCounts = grid['counts'] is Map
            ? JsonRow.from(grid['counts'] as Map)
            : <String, dynamic>{};
        List<JsonRow> staff = [];
        if (_isHod) {
          staff = await _profileService.fetchStaffDirectory(widget.user.email);
        }
        if (!mounted) return;
        setState(() {
          _studentsByLevel = rawLevels;
          _levelCounts = {
            '100': _toInt(rawCounts['100']),
            '200': _toInt(rawCounts['200']),
            '300': _toInt(rawCounts['300']),
            '400': _toInt(rawCounts['400']),
            'total': _toInt(rawCounts['total']),
          };
          _staffDirectory = staff;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openAcademicSection(int subTab) {
    setState(() {
      _academicInitialTab = subTab;
      _bottomTab = 1;
    });
  }

  void _openProfile(String displayName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          email: widget.user.email,
          fullName: displayName,
          roleKey: _roleKey,
          onAvatarUpdated: (newAvatar) {
            if (!mounted) return;
            setState(() {
              _profile = {
                ...?_profile,
                'avatar_data': newAvatar,
              };
            });
          },
        ),
      ),
    ).then((_) {
      if (mounted) _initHub();
    });
  }

  Future<void> _logout() async {
    await SecurityService.clearAllOnLogout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Widget _buildUserAvatar({
    required String name,
    required Color accent,
    Map<String, dynamic>? row,
    double radius = 18,
  }) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'E';
    final raw = (row?['avatar_data'] ??
            row?['avatar_url'] ??
            row?['profile_image'] ??
            row?['photo_url'] ??
            row?['avatar'] ??
            '')
        .toString()
        .trim();

    Widget fallbackInitial() {
      return CircleAvatar(
        radius: radius,
        backgroundColor: accent.withValues(alpha: 0.2),
        child: Text(
          initial,
          style: TextStyle(
            color: accent,
            fontWeight: FontWeight.bold,
            fontSize: radius * 0.78,
          ),
        ),
      );
    }

    if (raw.isEmpty || raw.startsWith('preset:')) {
      return fallbackInitial();
    }

    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return ClipOval(
        child: Container(
          width: radius * 2,
          height: radius * 2,
          color: accent.withValues(alpha: 0.2),
          child: Image.network(
            raw,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallbackInitial(),
          ),
        ),
      );
    }

    try {
      final cleanB64 = raw.contains(',') ? raw.split(',').last : raw;
      return CircleAvatar(
        radius: radius,
        backgroundColor: accent.withValues(alpha: 0.2),
        backgroundImage: MemoryImage(base64Decode(cleanB64)),
      );
    } catch (_) {
      return fallbackInitial();
    }
  }

  List<ElectricNavItem> _navItemsForRole() {
    if (_isStudent) {
      return const [
        ElectricNavItem(
          icon: Icons.bolt_rounded,
          selectedIcon: Icons.bolt_rounded,
          label: 'Home',
        ),
        ElectricNavItem(
          icon: Icons.menu_book_rounded,
          selectedIcon: Icons.menu_book_rounded,
          label: 'Study',
        ),
        ElectricNavItem(
          icon: Icons.groups_rounded,
          selectedIcon: Icons.groups_rounded,
          label: 'People',
        ),
        ElectricNavItem(
          icon: Icons.storefront_rounded,
          selectedIcon: Icons.storefront_rounded,
          label: 'Market',
        ),
        ElectricNavItem(
          icon: Icons.settings_rounded,
          selectedIcon: Icons.settings_rounded,
          label: 'Settings',
        ),
      ];
    }
    if (_isHod) {
      return const [
        ElectricNavItem(
          icon: Icons.admin_panel_settings_rounded,
          selectedIcon: Icons.admin_panel_settings_rounded,
          label: 'Command',
        ),
        ElectricNavItem(
          icon: Icons.menu_book_rounded,
          selectedIcon: Icons.menu_book_rounded,
          label: 'Academics',
        ),
        ElectricNavItem(
          icon: Icons.account_balance_rounded,
          selectedIcon: Icons.account_balance_rounded,
          label: 'Dept Info',
        ),
        ElectricNavItem(
          icon: Icons.settings_rounded,
          selectedIcon: Icons.settings_rounded,
          label: 'Settings',
        ),
      ];
    }
    return const [
      ElectricNavItem(
        icon: Icons.bolt_rounded,
        selectedIcon: Icons.bolt_rounded,
        label: 'Busbar',
      ),
      ElectricNavItem(
        icon: Icons.menu_book_rounded,
        selectedIcon: Icons.menu_book_rounded,
        label: 'Academics',
      ),
      ElectricNavItem(
        icon: Icons.campaign_rounded,
        selectedIcon: Icons.campaign_rounded,
        label: 'Notices',
      ),
      ElectricNavItem(
        icon: Icons.settings_rounded,
        selectedIcon: Icons.settings_rounded,
        label: 'Settings',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(_roleKey);
        final rawName = (_profile?['full_name'] ?? '').toString().trim();
        final displayName =
            rawName.isNotEmpty ? rawName : widget.user.fullName;
        final levelLabel = (_profile?['level'] ?? '').toString().trim();
        final hubSubtitle = _isStudent
            ? 'STUDENT HUB \u2022 LEVEL ${levelLabel.isNotEmpty ? levelLabel : '---'}'
            : (_isHod ? 'HOD CONTROL ROOM' : 'LECTURER BUSBAR');
        final navItems = _navItemsForRole();
        final safeIndex = _bottomTab.clamp(0, navItems.length - 1);

        return Scaffold(
          backgroundColor: p.canvas,
          extendBody: false,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            titleSpacing: 4,
            title: Row(
              children: [
                EleesaCrestLogo(size: 32, accent: p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ELEESA Hub',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: p.textPrimary,
                        ),
                      ),
                      Text(
                        hubSubtitle,
                        style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w800,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnnouncementsScreen(
                        userRole: _roleKey,
                        userName: displayName,
                        userEmail: widget.user.email,
                      ),
                    ),
                  ),
                  child: const EleesaColoredIcon(
                    Icons.notifications_active_rounded,
                    color: EleesaIconColors.amber,
                    secondaryColor: EleesaIconColors.coral,
                    size: 34,
                    iconSize: 17,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: eleesaTheme.toggleTheme,
                  child: EleesaColoredIcon(
                    p.isDark
                        ? Icons.wb_sunny_rounded
                        : Icons.nightlight_round,
                    color: p.isDark
                        ? EleesaIconColors.amber
                        : EleesaIconColors.violet,
                    size: 34,
                    iconSize: 17,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 3, right: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _initHub,
                  child: const EleesaColoredIcon(
                    Icons.sync_rounded,
                    color: EleesaIconColors.emerald,
                    secondaryColor: EleesaIconColors.cyan,
                    size: 34,
                    iconSize: 17,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: GestureDetector(
                  onTap: () => _openProfile(displayName),
                  child: _buildUserAvatar(
                    name: displayName,
                    accent: p.accent,
                    row: _profile,
                    radius: 16,
                  ),
                ),
              ),
            ],
          ),
          drawer: _buildCategorizedDrawer(p, displayName),
          body: _buildBodyForTab(p, displayName, safeIndex),
          bottomNavigationBar: ElectricGlassNavBar(
            selectedIndex: safeIndex,
            onDestinationSelected: (idx) => setState(() => _bottomTab = idx),
            accentColor: p.accent,
            surfaceColor: p.surface,
            textPrimary: p.textPrimary,
            textSecondary: p.textSecondary,
            isDark: p.isDark,
            items: navItems,
          ),
        );
      },
    );
  }

  Widget _buildBodyForTab(
      EleesaPalette p, String displayName, int activeIndex) {
    final userLevel = _resolvedUserLevel;

    if (activeIndex == 1) {
      return AcademicHubScreen(
        key: ValueKey('acad_$_academicInitialTab'),
        email: widget.user.email,
        fullName: displayName,
        roleKey: _roleKey,
        userLevel: userLevel,
        initialTab: _academicInitialTab,
        embedded: true,
      );
    }

    if (_isStudent) {
      if (activeIndex == 2) {
        return Wave4CommunityHub(
          key: const ValueKey('wave4_people'),
          initialTabIndex: 0,
          embeddedInBottomNav: true,
          userRole: _roleKey,
          userName: displayName,
          userLevel: userLevel,
          accentColor: p.accent,
        );
      }
      if (activeIndex == 3) {
        return Wave4CommunityHub(
          key: const ValueKey('wave4_market'),
          initialTabIndex: 1,
          embeddedInBottomNav: true,
          userRole: _roleKey,
          userName: displayName,
          userLevel: userLevel,
          accentColor: p.accent,
        );
      }
      if (activeIndex == 4) {
        return SettingsScreen(
          email: widget.user.email,
          fullName: displayName,
          roleKey: _roleKey,
          onLogout: _logout,
          embedded: true,
        );
      }
    } else {
      if (activeIndex == 2) {
        if (_isHod) {
          return DepartmentDirectoryScreen(
            email: widget.user.email,
            roleKey: _roleKey,
            initialTab: 0,
          );
        }
        return AnnouncementsScreen(
          userRole: _roleKey,
          userName: displayName,
          userEmail: widget.user.email,
          embedded: true,
        );
      }
      if (activeIndex == 3) {
        return SettingsScreen(
          email: widget.user.email,
          fullName: displayName,
          roleKey: _roleKey,
          onLogout: _logout,
          embedded: true,
        );
      }
    }

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }

    return RefreshIndicator(
      onRefresh: _initHub,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          if (_isStudent) ...[
            _buildStudentHub(p, displayName),
            const SizedBox(height: 16),
            _buildStudentAcademicWidgets(p),
          ],
          if (!_isStudent && !_isHod) _buildLecturerHub(p, displayName),
          if (_isHod) _buildHodHub(p, displayName),
        ],
      ),
    );
  }

  Widget _buildStudentAcademicWidgets(EleesaPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'QUICK ACCESS COMMANDS',
          style: TextStyle(
            color: p.accent,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _quickTile(
              p,
              icon: Icons.menu_book_rounded,
              iconColor: EleesaIconColors.cyan,
              title: 'Courses ($_totalCourses)',
              sub: 'Syllabi & Credits',
              onTap: () => _openAcademicSection(0),
            ),
            const SizedBox(width: 8),
            _quickTile(
              p,
              icon: Icons.schedule_rounded,
              iconColor: EleesaIconColors.amber,
              title: 'Timetables',
              sub: 'Lectures & Exams',
              onTap: () => _openAcademicSection(1),
            ),
            const SizedBox(width: 8),
            _quickTile(
              p,
              icon: Icons.badge_rounded,
              iconColor: EleesaIconColors.violet,
              title: 'Faculty',
              sub: 'Staff & Hours',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DepartmentDirectoryScreen(
                    email: widget.user.email,
                    roleKey: _roleKey,
                    initialTab: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _buildScheduleSnapshotSection(p, headerLabel: 'TIMETABLE SNAPSHOT'),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ACADEMIC CALENDAR HIGHLIGHTS',
              style: TextStyle(
                color: p.accent,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            GestureDetector(
              onTap: () => _openAcademicSection(2),
              child: Text(
                'All Dates \u2192',
                style: TextStyle(
                  color: p.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ..._calendarHighlights.take(3).map(
          (ev) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                const EleesaColoredIcon(
                  Icons.event_note_rounded,
                  color: EleesaIconColors.teal,
                  secondaryColor: EleesaIconColors.blue,
                  size: 36,
                  iconSize: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (ev['title'] ?? '').toString(),
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${ev['event_date']} \u2022 ${ev['category']}',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleSnapshotSection(
    EleesaPalette p, {
    required String headerLabel,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              headerLabel,
              style: TextStyle(
                color: p.accent,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            GestureDetector(
              onTap: () => _openAcademicSection(1),
              child: Text(
                'Full Timetable \u2192',
                style: TextStyle(
                  color: p.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_todaySchedule.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Text(
              'No lecture slots scheduled yet.',
              style: TextStyle(color: p.textSecondary, fontSize: 12.5),
            ),
          )
        else
          ..._todaySchedule.take(3).map(
            (slot) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      (slot['course_code'] ?? '').toString(),
                      style: TextStyle(
                        color: p.accent,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (slot['course_title'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${slot['day_or_date']} \u2022 ${slot['time_slot']} \u2022 ${slot['venue']}',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _quickTile(
    EleesaPalette p, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EleesaColoredIcon(
                icon,
                color: iconColor,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textSecondary, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openWave3Direct(EleesaPalette p, String displayName, int tabIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Wave3HubScreen(
          initialTabIndex: tabIndex,
          userRole: _roleKey,
          userName: displayName,
          userEmail: widget.user.email,
          userLevel: _resolvedUserLevel,
          accentColor: p.accent,
        ),
      ),
    );
  }

  void _openWave3FromDrawer(EleesaPalette p, String displayName, int tabIndex) {
    Navigator.pop(context);
    _openWave3Direct(p, displayName, tabIndex);
  }

  Widget _buildCategorizedDrawer(EleesaPalette p, String displayName) {
    final userLevel = _resolvedUserLevel;
    final settingsIndex = _navItemsForRole().length - 1;

    return Drawer(
      backgroundColor: p.surface,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          children: [
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                _openProfile(displayName);
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    _buildUserAvatar(
                      name: displayName,
                      accent: p.accent,
                      row: _profile,
                      radius: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _roleKey.toUpperCase(),
                            style: TextStyle(
                              color: p.accent,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: p.textSecondary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _drawerCategory(p, 'COMMAND & SCHEDULE'),
            _drawerTile(
              p,
              Icons.dashboard_rounded,
              EleesaIconColors.cyan,
              _isHod
                  ? 'HoD Command Dashboard'
                  : (_isStaff ? 'Lecturer Busbar Home' : 'Home Dashboard'),
              () {
                Navigator.pop(context);
                setState(() => _bottomTab = 0);
              },
            ),
            _drawerTile(
              p,
              Icons.calendar_today_rounded,
              EleesaIconColors.amber,
              'Timetable & Calendar',
              () {
                Navigator.pop(context);
                _openAcademicSection(1);
              },
            ),
            _drawerTile(
              p,
              Icons.account_tree_rounded,
              EleesaIconColors.blue,
              'Courses & Curriculum',
              () {
                Navigator.pop(context);
                _openAcademicSection(0);
              },
            ),
            _drawerTile(
              p,
              Icons.biotech_rounded,
              EleesaIconColors.emerald,
              'Labs & Equipment',
              () => _openWave3FromDrawer(p, displayName, 1),
            ),
            const SizedBox(height: 10),
            _drawerCategory(
              p,
              _isStudent ? 'STUDY & ENGINEERING' : 'RESOURCES & PUBLICATIONS',
            ),
            _drawerTile(
              p,
              Icons.folder_special_rounded,
              EleesaIconColors.teal,
              'Resource Library & Uploads',
              () => _openWave3FromDrawer(p, displayName, 0),
            ),
            _drawerTile(
              p,
              Icons.science_rounded,
              EleesaIconColors.violet,
              _isStudent
                  ? 'Projects & Research'
                  : 'Past Projects (Open Source PDFs)',
              () => _openWave3FromDrawer(p, displayName, 2),
            ),
            _drawerTile(
              p,
              Icons.engineering_rounded,
              EleesaIconColors.orange,
              _isStudent
                  ? 'Industrial Attachment (Apply)'
                  : 'Post Internship Links & Forms',
              () => _openWave3FromDrawer(p, displayName, 3),
            ),
            if (_isStudent) ...[
              _drawerTile(
                p,
                Icons.calculate_rounded,
                EleesaIconColors.cyan,
                'EEE Tools & CWA Calc',
                () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Wave5ToolsHub(
                        initialTabIndex: 0,
                        userRole: _roleKey,
                        userName: displayName,
                        userLevel: userLevel,
                        accentColor: p.accent,
                      ),
                    ),
                  );
                },
              ),
              _drawerTile(
                p,
                Icons.description_rounded,
                EleesaIconColors.amber,
                'Forms & Downloads',
                () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Wave5ToolsHub(
                        initialTabIndex: 1,
                        userRole: _roleKey,
                        userName: displayName,
                        userLevel: userLevel,
                        accentColor: p.accent,
                      ),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 10),
            _drawerCategory(p, 'COMMUNITY, SOCIAL & MARKET'),
            _drawerTile(
              p,
              Icons.campaign_rounded,
              EleesaIconColors.coral,
              'Notices & IEEE/GhIE Events',
              () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AnnouncementsScreen(
                      userRole: _roleKey,
                      userName: displayName,
                      userEmail: widget.user.email,
                    ),
                  ),
                );
              },
            ),
            _drawerTile(
              p,
              Icons.people_alt_rounded,
              EleesaIconColors.blue,
              'Know Your People (Social Profiles)',
              () {
                Navigator.pop(context);
                if (_isStudent) {
                  setState(() => _bottomTab = 2);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Wave4CommunityHub(
                        initialTabIndex: 0,
                        userRole: _roleKey,
                        userName: displayName,
                        userLevel: userLevel,
                        accentColor: p.accent,
                      ),
                    ),
                  );
                }
              },
            ),
            _drawerTile(
              p,
              Icons.storefront_rounded,
              EleesaIconColors.emerald,
              'ELEESA Online Shop',
              () {
                Navigator.pop(context);
                if (_isStudent) {
                  setState(() => _bottomTab = 3);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Wave4CommunityHub(
                        initialTabIndex: 1,
                        userRole: _roleKey,
                        userName: displayName,
                        userLevel: userLevel,
                        accentColor: p.accent,
                      ),
                    ),
                  );
                }
              },
            ),
            if (_isStudent)
              _drawerTile(
                p,
                Icons.support_agent_rounded,
                EleesaIconColors.teal,
                'Feedback & Help Desk',
                () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Wave5ToolsHub(
                        initialTabIndex: 2,
                        userRole: _roleKey,
                        userName: displayName,
                        userLevel: userLevel,
                        accentColor: p.accent,
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 10),
            _drawerCategory(p, 'DEPARTMENT & ACCOUNT'),
            _drawerTile(
              p,
              _isHod ? Icons.edit_note_rounded : Icons.info_rounded,
              EleesaIconColors.emerald,
              _isHod
                  ? 'Edit Department Information'
                  : 'About the Department',
              () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DepartmentDirectoryScreen(
                      email: widget.user.email,
                      roleKey: _roleKey,
                      initialTab: 0,
                    ),
                  ),
                );
              },
            ),
            _drawerTile(
              p,
              Icons.badge_rounded,
              EleesaIconColors.amber,
              'Staff Directory',
              () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DepartmentDirectoryScreen(
                      email: widget.user.email,
                      roleKey: _roleKey,
                      initialTab: 1,
                    ),
                  ),
                );
              },
            ),
            _drawerTile(
              p,
              Icons.account_circle_rounded,
              EleesaIconColors.cyan,
              'Profile & Encrypted Vault',
              () {
                Navigator.pop(context);
                _openProfile(displayName);
              },
            ),
            _drawerTile(
              p,
              Icons.settings_rounded,
              EleesaIconColors.violet,
              'Settings & Appearance',
              () {
                Navigator.pop(context);
                setState(() => _bottomTab = settingsIndex);
              },
            ),
            Divider(height: 16, color: p.border),
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              leading: const EleesaColoredIcon(
                Icons.logout_rounded,
                color: EleesaIconColors.coral,
                size: 32,
                iconSize: 16,
                borderRadius: 9,
              ),
              title: const Text(
                'Sign Out',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () {
                Navigator.pop(context);
                _logout();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerCategory(EleesaPalette p, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Text(
        label,
        style: TextStyle(
          color: p.accent,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _drawerTile(
    EleesaPalette p,
    IconData icon,
    Color iconColor,
    String title,
    VoidCallback onTap,
  ) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: EleesaColoredIcon(
        icon,
        color: iconColor,
        size: 32,
        iconSize: 16,
        borderRadius: 9,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: p.textPrimary,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      onTap: onTap,
    );
  }

  Widget _buildStudentHub(EleesaPalette palette, String displayName) {
    final p = _profile ?? {};
    final rawLevel = (p['level'] ?? '').toString().trim();
    final level = rawLevel.isNotEmpty ? rawLevel : '---';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudentOscilloscopeHeader(
          studentName: displayName,
          level: level,
          indexNumber: (p['index_number'] ?? '').toString(),
          onProfileTap: () => _openProfile(displayName),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              const EleesaColoredIcon(
                Icons.verified_user_rounded,
                color: EleesaIconColors.cyan,
                secondaryColor: EleesaIconColors.emerald,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Assigned Table: level_${level}_students',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Track: ${p['specialization'] ?? 'Electrical & Electronic Engineering'}',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _bottomTab = 4),
                child: Text(
                  'Settings',
                  style: TextStyle(
                    color: palette.accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLecturerHub(EleesaPalette palette, String displayName) {
    final p = _profile ?? {};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LecturerBusbarHeader(
          lecturerName: displayName,
          titleAndSpec:
              '${p['academic_title'] ?? 'Lecturer'}  \u2022  ${p['specialization'] ?? 'EEE Faculty'}',
          totalStudents: _levelCounts['total'] ?? 0,
          onProfileTap: () => _openProfile(displayName),
        ),
        const SizedBox(height: 14),
        Text(
          'FACULTY TEACHING & UPLOAD CONSOLE',
          style: TextStyle(
            color: palette.accent,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _quickTile(
              palette,
              icon: Icons.picture_as_pdf_rounded,
              iconColor: EleesaIconColors.coral,
              title: 'Past Projects',
              sub: 'Upload PDF Archive',
              onTap: () => _openWave3Direct(palette, displayName, 2),
            ),
            const SizedBox(width: 8),
            _quickTile(
              palette,
              icon: Icons.engineering_rounded,
              iconColor: EleesaIconColors.emerald,
              title: 'Internship Slot',
              sub: 'Post Form / PDF',
              onTap: () => _openWave3Direct(palette, displayName, 3),
            ),
            const SizedBox(width: 8),
            _quickTile(
              palette,
              icon: Icons.menu_book_rounded,
              iconColor: EleesaIconColors.blue,
              title: 'Courses ($_totalCourses)',
              sub: 'Syllabi & Notes',
              onTap: () => _openAcademicSection(0),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildFourLevelStudentInspector(
          palette,
          accentColor: EleesaColors.highVoltageAmber,
        ),
        const SizedBox(height: 16),
        _buildScheduleSnapshotSection(
          palette,
          headerLabel: 'DEPARTMENT LECTURE SCHEDULE',
        ),
      ],
    );
  }

  Widget _buildHodHub(EleesaPalette palette, String displayName) {
    const emerald = Color(0xFF10B981);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HodMainGridHeader(
          hodName: displayName,
          levelCounts: _levelCounts,
          onProfileTap: () => _openProfile(displayName),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: emerald.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: [
              const EleesaColoredIcon(
                Icons.edit_document,
                color: EleesaIconColors.emerald,
                secondaryColor: EleesaIconColors.teal,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Department Profile & Visitor Portal',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'HoD-only: Edit mission, overview & contacts across all 3 hubs and Visitor screen',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: emerald,
                  foregroundColor: const Color(0xFF061018),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DepartmentDirectoryScreen(
                      email: widget.user.email,
                      roleKey: _roleKey,
                      initialTab: 0,
                    ),
                  ),
                ),
                child: const Text(
                  'Edit Info',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _quickTile(
              palette,
              icon: Icons.picture_as_pdf_rounded,
              iconColor: EleesaIconColors.coral,
              title: 'Past Projects',
              sub: 'Upload PDFs',
              onTap: () => _openWave3Direct(palette, displayName, 2),
            ),
            const SizedBox(width: 8),
            _quickTile(
              palette,
              icon: Icons.engineering_rounded,
              iconColor: EleesaIconColors.emerald,
              title: 'Internships',
              sub: 'Post Form/PDF',
              onTap: () => _openWave3Direct(palette, displayName, 3),
            ),
            const SizedBox(width: 8),
            _quickTile(
              palette,
              icon: Icons.campaign_rounded,
              iconColor: EleesaIconColors.amber,
              title: 'Notices',
              sub: 'Broadcast Alert',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AnnouncementsScreen(
                    userRole: _roleKey,
                    userName: displayName,
                    userEmail: widget.user.email,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildFourLevelStudentInspector(palette, accentColor: emerald),
        const SizedBox(height: 18),
        Text(
          'DEPARTMENT FACULTY & STAFF REGISTRY',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: palette.accent,
          ),
        ),
        const SizedBox(height: 8),
        if (_staffDirectory.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: Text(
              'No staff profiles registered yet.',
              style: TextStyle(color: palette.textSecondary),
            ),
          )
        else
          ..._staffDirectory.map(
            (s) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: ListTile(
                leading: _buildUserAvatar(
                  name: (s['full_name'] ?? 'S').toString(),
                  accent: emerald,
                  row: s,
                  radius: 20,
                ),
                title: Text(
                  '${s['academic_title'] ?? 'Staff'} ${s['full_name'] ?? ''}',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'ID: ${s['staff_id']} \u2022 ${s['specialization']}\nPhone: ${s['phone']} \u2022 Hours: ${s['office_hours']}',
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFourLevelStudentInspector(
    EleesaPalette palette, {
    required Color accentColor,
  }) {
    final rawList = _toRowList(_studentsByLevel[_selectedLevelTab]);
    final filtered = rawList.where((st) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return (st['full_name'] ?? '').toString().toLowerCase().contains(q) ||
          (st['index_number'] ?? '').toString().toLowerCase().contains(q) ||
          (st['specialization'] ?? '').toString().toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '4-LEVEL STUDENT DATABASE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: accentColor,
              ),
            ),
            Text(
              'Table: level_${_selectedLevelTab}_students',
              style: TextStyle(
                fontSize: 11.5,
                color: palette.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: ['100', '200', '300', '400'].map((lvl) {
            final selected = _selectedLevelTab == lvl;
            final count = _levelCounts[lvl] ?? 0;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  label: Text('Lvl $lvl ($count)'),
                  selected: selected,
                  selectedColor: accentColor.withValues(alpha: 0.22),
                  backgroundColor: palette.surface,
                  side: BorderSide(
                    color: selected ? accentColor : palette.border,
                  ),
                  labelStyle: TextStyle(
                    color: selected ? accentColor : palette.textSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                  ),
                  onSelected: (_) => setState(() => _selectedLevelTab = lvl),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        TextField(
          style: TextStyle(color: palette.textPrimary),
          decoration: InputDecoration(
            hintText: 'Search Level $_selectedLevelTab by name or index...',
            hintStyle: TextStyle(color: palette.textSecondary, fontSize: 13),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(8.0),
              child: EleesaColoredIcon(
                Icons.search_rounded,
                color: accentColor,
                size: 30,
                iconSize: 16,
                borderRadius: 8,
              ),
            ),
            filled: true,
            fillColor: palette.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: palette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accentColor),
            ),
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Text(
              'No students recorded in level_${_selectedLevelTab}_students yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary),
            ),
          )
        else
          ...filtered.map(
            (st) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: ExpansionTile(
                iconColor: accentColor,
                collapsedIconColor: palette.textSecondary,
                leading: _buildUserAvatar(
                  name: (st['full_name'] ?? 'S').toString(),
                  accent: accentColor,
                  row: st,
                  radius: 20,
                ),
                title: Text(
                  (st['full_name'] ?? '').toString(),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'Index: ${st['index_number']}  \u2022  ${st['specialization']}',
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  Divider(color: palette.border),
                  _detailRow(palette, 'Email', (st['email'] ?? '').toString()),
                  _detailRow(palette, 'Gender', (st['gender'] ?? '').toString()),
                  _detailRow(
                    palette,
                    'Date of Birth (Decrypted)',
                    (st['dob'] ?? '').toString(),
                  ),
                  _detailRow(
                    palette,
                    'Phone (Decrypted)',
                    (st['phone'] ?? '').toString(),
                  ),
                  _detailRow(
                    palette,
                    'Hostel (Decrypted)',
                    (st['hostel'] ?? '').toString(),
                  ),
                  _detailRow(
                    palette,
                    'Emergency Contact',
                    (st['emergency_contact'] ?? '').toString(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _detailRow(EleesaPalette palette, String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              val,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}