import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../theme/theme_controller.dart';

typedef W4Map = Map<String, dynamic>;

class Wave4CommunityHub extends StatefulWidget {
  final int initialTabIndex; // 0 = People, 1 = Store, 2 = Notices & Events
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
  String _searchQuery = '';
  String _peopleFilter = 'ALL';
  String _storeCategory = 'ALL';

  List<W4Map> _people = [];
  List<W4Map> _storeItems = [];
  List<W4Map> _notices = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadWave4();
  }

  @override
  void didUpdateWidget(covariant Wave4CommunityHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTabIndex != widget.initialTabIndex &&
        widget.initialTabIndex >= 0 &&
        widget.initialTabIndex <= 2) {
      _tabController.animateTo(widget.initialTabIndex);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadWave4() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        http.get(Uri.parse('$_baseUrl/api/wave4/people')),
        http.get(Uri.parse('$_baseUrl/api/wave4/store')),
        http.get(Uri.parse('$_baseUrl/api/wave4/notices')),
      ]);
      final pJson = jsonDecode(res[0].body) as W4Map;
      final sJson = jsonDecode(res[1].body) as W4Map;
      final nJson = jsonDecode(res[2].body) as W4Map;
      if (!mounted) return;
      setState(() {
        _people = List<W4Map>.from(pJson['people'] ?? []);
        _storeItems = List<W4Map>.from(sJson['items'] ?? []);
        _notices = List<W4Map>.from(nJson['notices'] ?? []);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: eleesaTheme.isDark
            ? const Color(0xFF1E293B)
            : const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  (IconData, Color) _storeCategoryStyle(String category, bool isDark) {
    switch (category) {
      case 'Lab & Circuit Kits':
        return (
          Icons.memory_rounded,
          isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
        );
      case 'Calculators':
        return (
          Icons.calculate_rounded,
          isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
        );
      case 'Textbooks':
        return (
          Icons.menu_book_rounded,
          isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
        );
      case 'Safety & Apparel':
        return (
          Icons.engineering_rounded,
          isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
        );
      default:
        return (
          Icons.handyman_rounded,
          isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
        );
    }
  }

  (IconData, Color) _noticeCategoryStyle(String category, bool isDark) {
    switch (category) {
      case 'IEEE / GhIE Event':
        return (
          Icons.bolt_rounded,
          isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
        );
      case 'Competition':
        return (
          Icons.emoji_events_rounded,
          isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
        );
      case 'Academic Alert':
        return (
          Icons.notification_important_rounded,
          isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
        );
      default:
        return (
          Icons.campaign_rounded,
          isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
        );
    }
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
        final amber =
            p.isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
        final violet =
            p.isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);

        final tabBar = TabBar(
          controller: _tabController,
          indicatorColor: accent,
          indicatorWeight: 3,
          labelColor: accent,
          unselectedLabelColor: p.textSecondary,
          labelStyle:
              const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          tabs: const [
            Tab(icon: Icon(Icons.people_alt_rounded, size: 19), text: 'People'),
            Tab(
                icon: Icon(Icons.storefront_rounded, size: 19),
                text: 'Jiji Store'),
            Tab(icon: Icon(Icons.campaign_rounded, size: 19), text: 'Notices'),
          ],
        );

        final bodyContent = _loading
            ? Center(child: CircularProgressIndicator(color: accent))
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildPeopleTab(p, accent, emerald, amber, violet),
                  _buildStoreTab(p, accent, emerald, amber),
                  _buildNoticesTab(p, accent, amber),
                ],
              );

        final fab = _tabController.index == 0
            ? null
            : FloatingActionButton.extended(
                backgroundColor:
                    _tabController.index == 1 ? emerald : accent,
                foregroundColor: _tabController.index == 1
                    ? Colors.white
                    : (p.isDark ? const Color(0xFF061018) : Colors.white),
                icon: Icon(_tabController.index == 1
                    ? Icons.add_shopping_cart_rounded
                    : Icons.campaign_rounded),
                label: Text(
                  _tabController.index == 1 ? 'Sell Item' : 'Post Notice',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onPressed: _tabController.index == 1
                    ? () => _openSellItemDialog(p, emerald)
                    : () => _openPostNoticeDialog(p, accent),
              );

        if (widget.embeddedInBottomNav) {
          return Scaffold(
            backgroundColor: p.canvas,
            floatingActionButton: fab,
            body: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border(bottom: BorderSide(color: p.border)),
                  ),
                  child: tabBar,
                ),
                Expanded(child: bodyContent),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            title: Text(
              'ELEESA Community & Store',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              IconButton(
                icon: Icon(Icons.refresh_rounded, color: accent),
                tooltip: 'Sync Community Hub',
                onPressed: _loadWave4,
              ),
            ],
            bottom: tabBar,
          ),
          floatingActionButton: fab,
          body: bodyContent,
        );
      },
    );
  }

  // ==================== 1. KNOW YOUR PEOPLE ====================
  Widget _buildPeopleTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
    Color violet,
  ) {
    final q = _searchQuery.toLowerCase();
    final filtered = _people.where((person) {
      final matchesRole = _peopleFilter == 'ALL' ||
          '${person['role_group']}'.toLowerCase() ==
              _peopleFilter.toLowerCase();
      final matchesQuery = q.isEmpty ||
          '${person['full_name']}'.toLowerCase().contains(q) ||
          '${person['specialty_or_portfolio']}'.toLowerCase().contains(q) ||
          '${person['title_or_level']}'.toLowerCase().contains(q);
      return matchesRole && matchesQuery;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: [
        TextField(
          style: TextStyle(color: p.textPrimary, fontSize: 13.5),
          onChanged: (v) => setState(() => _searchQuery = v),
          decoration: InputDecoration(
            hintText: 'Search students, executives, lecturers, or alumni...',
            hintStyle: TextStyle(color: p.textSecondary, fontSize: 13),
            prefixIcon: Icon(Icons.search_rounded, color: accent),
            filled: true,
            fillColor: p.surface,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: p.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children:
                ['ALL', 'Student', 'Executive', 'Lecturer', 'Alumni'].map((grp) {
              final sel = _peopleFilter == grp;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                      grp == 'ALL' ? 'Everyone (${_people.length})' : grp),
                  selected: sel,
                  selectedColor:
                      accent.withValues(alpha: p.isDark ? 0.22 : 0.14),
                  backgroundColor: p.surface,
                  labelStyle: TextStyle(
                    color: sel ? accent : p.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  side: BorderSide(color: sel ? accent : p.border),
                  onSelected: (_) => setState(() => _peopleFilter = grp),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _emptyCard(
            p: p,
            icon: Icons.people_outline_rounded,
            color: accent,
            title: 'No Matching Profiles',
            message: 'Try clearing your search or switching role filters.',
          )
        else
          ...filtered.map((person) {
            final name = '${person['full_name']}';
            final initials = name.isNotEmpty ? name[0].toUpperCase() : 'E';
            final group = '${person['role_group']}';
            final badgeColor = group == 'Lecturer'
                ? amber
                : (group == 'Executive'
                    ? emerald
                    : (group == 'Alumni' ? violet : accent));
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: badgeColor.withValues(alpha: 0.16),
                    child: Text(
                      initials,
                      style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ),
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
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                            _chip(group, badgeColor),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${person['title_or_level']} • ${person['specialty_or_portfolio']}',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${person['email']}  •  ${person['phone']}',
                          style:
                              TextStyle(color: p.textSecondary, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  // ==================== 2. ELEESA STORE (JIJI STYLE) ====================
  Widget _buildStoreTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
  ) {
    final cats = [
      'ALL',
      'Lab & Circuit Kits',
      'Calculators',
      'Textbooks',
      'Safety & Apparel',
      'Student Services',
    ];
    final visible = _storeCategory == 'ALL'
        ? _storeItems
        : _storeItems
            .where((i) => '${i['category']}' == _storeCategory)
            .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: cats.map((cat) {
              final sel = _storeCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                      cat == 'ALL' ? 'All Items (${_storeItems.length})' : cat),
                  selected: sel,
                  selectedColor:
                      emerald.withValues(alpha: p.isDark ? 0.22 : 0.14),
                  backgroundColor: p.surface,
                  labelStyle: TextStyle(
                    color: sel ? emerald : p.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  side: BorderSide(color: sel ? emerald : p.border),
                  onSelected: (_) => setState(() => _storeCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          _emptyCard(
            p: p,
            icon: Icons.storefront_rounded,
            color: emerald,
            title: 'No Listings in This Category',
            message: 'Tap "Sell Item" below to list kits, books, or tools.',
          )
        else
          ...visible.map((item) {
            final isSold = '${item['status']}'.toLowerCase() == 'sold';
            final catName = '${item['category']}';
            final (catIcon, catColor) = _storeCategoryStyle(catName, p.isDark);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _iconBadge(catIcon, catColor, size: 38, iconSize: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _chip(catName, catColor),
                            _chip('${item['condition']}', amber),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'GHS ${item['price_ghs']}',
                        style: TextStyle(
                          color: isSold ? p.textSecondary : emerald,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${item['title']}',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item['description']}',
                    style: TextStyle(color: p.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${item['seller_name']} (Lvl ${item['seller_level']}) • ${item['location']}',
                          style:
                              TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: emerald),
                          foregroundColor: emerald,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 14),
                        label: Text(
                          '${item['seller_contact']}',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        onPressed: () {
                          Clipboard.setData(
                              ClipboardData(text: '${item['seller_contact']}'));
                          _snack(
                              'Copied ${item['seller_name']} phone number.');
                        },
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  // ==================== 3. NOTICES & IEEE/GHIE EVENTS ====================
  Widget _buildNoticesTab(EleesaPalette p, Color accent, Color amber) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: _notices.isEmpty
          ? [
              _emptyCard(
                p: p,
                icon: Icons.campaign_rounded,
                color: accent,
                title: 'No Notices Posted Yet',
                message: 'Tap "Post Notice" below to share IEEE/GhIE updates.',
              )
            ]
          : _notices.map((n) {
              final catName = '${n['category']}';
              final (catIcon, catColor) =
                  _noticeCategoryStyle(catName, p.isDark);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _iconBadge(catIcon, catColor, size: 36, iconSize: 19),
                        const SizedBox(width: 10),
                        _chip(catName, catColor),
                        const Spacer(),
                        Text(
                          '${n['event_date']}',
                          style: TextStyle(
                            color: amber,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${n['title']}',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${n['body']}',
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'By ${n['posted_by']} • ${n['venue']}',
                            style: TextStyle(
                                color: p.textSecondary, fontSize: 12),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            await http.post(Uri.parse(
                                '$_baseUrl/api/wave4/notices/${n['notice_id']}/rsvp'));
                            _snack('RSVP confirmed!');
                            _loadWave4();
                          },
                          icon: Icon(Icons.how_to_reg_rounded,
                              size: 16, color: accent),
                          label: Text(
                            'RSVP (${n['rsvp_count']})',
                            style: TextStyle(
                                color: accent, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
    );
  }

  void _openSellItemDialog(EleesaPalette p, Color emerald) {
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final locCtrl = TextEditingController(text: 'Tarkwa Campus');
    final descCtrl = TextEditingController();
    String category = 'Lab & Circuit Kits';
    String condition = 'Neatly Used';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
        title: Row(
          children: [
            _iconBadge(Icons.storefront_rounded, emerald,
                size: 36, iconSize: 20),
            const SizedBox(width: 10),
            Text(
              'List Item on ELEESA Store',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(p, titleCtrl, 'Item Title (e.g. ESP32 Kit)'),
              _field(p, priceCtrl, 'Price in GHS (e.g. 180)'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                dropdownColor: p.surface,
                style: TextStyle(
                    color: p.textPrimary, fontWeight: FontWeight.w600),
                decoration: _dropdownDeco(p, 'Category'),
                items: [
                  'Lab & Circuit Kits',
                  'Calculators',
                  'Textbooks',
                  'Safety & Apparel',
                  'Student Services',
                ]
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => category = v ?? category,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: condition,
                dropdownColor: p.surface,
                style: TextStyle(
                    color: p.textPrimary, fontWeight: FontWeight.w600),
                decoration: _dropdownDeco(p, 'Condition'),
                items: ['Brand New', 'Neatly Used', 'Service']
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => condition = v ?? condition,
              ),
              _field(p, phoneCtrl, 'WhatsApp / Call Number'),
              _field(p, locCtrl, 'Hostel / Campus Location'),
              _field(p, descCtrl, 'Specs & Condition Details'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: emerald,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty ||
                  phoneCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx);
              await http.post(
                Uri.parse('$_baseUrl/api/wave4/store'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'title': titleCtrl.text.trim(),
                  'category': category,
                  'price_ghs': double.tryParse(priceCtrl.text.trim()) ?? 0,
                  'condition': condition,
                  'location': locCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'seller_name': widget.userName,
                  'seller_contact': phoneCtrl.text.trim(),
                  'seller_level': widget.userLevel,
                }),
              );
              _snack('Listing published to ELEESA Store!');
              _loadWave4();
            },
            child: const Text('Publish',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _openPostNoticeDialog(EleesaPalette p, Color accent) {
    final titleCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: 'Dec 02, 2026 • 01:00 PM');
    final venueCtrl =
        TextEditingController(text: 'Faculty of Engineering Auditorium');
    final bodyCtrl = TextEditingController();
    String category = 'IEEE / GhIE Event';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
        title: Row(
          children: [
            _iconBadge(Icons.campaign_rounded, accent, size: 36, iconSize: 20),
            const SizedBox(width: 10),
            Text(
              'Broadcast Notice or Event',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(p, titleCtrl, 'Announcement / Seminar Title'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                dropdownColor: p.surface,
                style: TextStyle(
                    color: p.textPrimary, fontWeight: FontWeight.w600),
                decoration: _dropdownDeco(p, 'Category'),
                items: [
                  'IEEE / GhIE Event',
                  'Department Notice',
                  'Competition',
                  'Academic Alert',
                ]
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => category = v ?? category,
              ),
              _field(p, dateCtrl, 'Date & Time'),
              _field(p, venueCtrl, 'Venue'),
              _field(p, bodyCtrl, 'Details'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor:
                  p.isDark ? const Color(0xFF061018) : Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty ||
                  bodyCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx);
              await http.post(
                Uri.parse('$_baseUrl/api/wave4/notices'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'title': titleCtrl.text.trim(),
                  'category': category,
                  'event_date': dateCtrl.text.trim(),
                  'venue': venueCtrl.text.trim(),
                  'body': bodyCtrl.text.trim(),
                  'posted_by': widget.userName,
                  'poster_role': widget.userRole,
                }),
              );
              _snack('Notice broadcast to ELEESA Grid!');
              _loadWave4();
            },
            child: const Text('Post',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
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

  Widget _field(EleesaPalette p, TextEditingController ctrl, String hint) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
        controller: ctrl,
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

  Widget _iconBadge(
    IconData icon,
    Color color, {
    double size = 40,
    double iconSize = 20,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }

  Widget _emptyCard({
    required EleesaPalette p,
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          _iconBadge(icon, color, size: 48, iconSize: 24),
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
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
