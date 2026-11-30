import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../theme/theme_controller.dart';

typedef JsonMap = Map<String, dynamic>;

class Wave3HubScreen extends StatefulWidget {
  final int initialTabIndex;
  final String userRole;
  final String userName;
  final String userEmail;
  final String userLevel;
  final Color accentColor;

  const Wave3HubScreen({
    super.key,
    this.initialTabIndex = 0,
    this.userRole = 'student',
    this.userName = 'Maxwell Amoah',
    this.userEmail = '',
    this.userLevel = '300',
    this.accentColor = const Color(0xFF00E5FF),
  });

  @override
  State<Wave3HubScreen> createState() => _Wave3HubScreenState();
}

class _Wave3HubScreenState extends State<Wave3HubScreen>
    with SingleTickerProviderStateMixin {
  static const String _baseUrl = 'https://eleesa-backend.onrender.com';

  late TabController _tabController;
  bool _loading = true;
  String? _error;

  String _selectedLevel = 'ALL';
  String _selectedLab = 'ALL';

  List<JsonMap> _resources = [];
  List<JsonMap> _equipment = [];
  List<JsonMap> _bookings = [];
  List<JsonMap> _projects = [];
  List<JsonMap> _attachments = [];

  bool get _isStaffOrAdmin {
    final r = widget.userRole.toLowerCase();
    return r == 'lecturer' || r == 'hod' || r == 'admin' || r == 'executive';
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _loadAllWave3();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllWave3() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resQuery = _isStaffOrAdmin
          ? '$_baseUrl/api/wave3/resources?includePending=true'
          : '$_baseUrl/api/wave3/resources';
      final responses = await Future.wait([
        http.get(Uri.parse(resQuery)),
        http.get(Uri.parse('$_baseUrl/api/wave3/labs')),
        http.get(Uri.parse('$_baseUrl/api/wave3/projects')),
        http.get(Uri.parse('$_baseUrl/api/wave3/attachments')),
      ]);

      final resJson = jsonDecode(responses[0].body) as JsonMap;
      final labJson = jsonDecode(responses[1].body) as JsonMap;
      final prjJson = jsonDecode(responses[2].body) as JsonMap;
      final attJson = jsonDecode(responses[3].body) as JsonMap;

      if (!mounted) return;
      setState(() {
        _resources = List<JsonMap>.from(resJson['resources'] ?? []);
        _equipment = List<JsonMap>.from(labJson['equipment'] ?? []);
        _bookings = List<JsonMap>.from(labJson['bookings'] ?? []);
        _projects = List<JsonMap>.from(prjJson['projects'] ?? []);
        _attachments = List<JsonMap>.from(attJson['attachments'] ?? []);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Grid sync delayed: $e';
        _loading = false;
      });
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

  String _mimeForExtension(String? ext) {
    switch ((ext ?? '').toLowerCase()) {
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'ppt':
      case 'pptx':
        return 'application/vnd.ms-powerpoint';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      default:
        return 'application/octet-stream';
    }
  }

  String _extFromDataUri(String uri) {
    if (uri.startsWith('data:application/pdf')) return 'pdf';
    if (uri.contains('wordprocessingml')) return 'docx';
    if (uri.startsWith('data:application/msword')) return 'doc';
    if (uri.contains('ms-powerpoint')) return 'pptx';
    if (uri.startsWith('data:image/png')) return 'png';
    if (uri.startsWith('data:image/jpeg')) return 'jpg';
    return 'bin';
  }

  Future<void> _handleResourceAction(
    EleesaPalette p,
    Color accent,
    JsonMap item,
  ) async {
    final fileUrl = '${item['file_url'] ?? ''}'.trim();
    final rawTitle = '${item['title'] ?? 'eleesa_resource'}'.trim();
    final safeBase = rawTitle
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '')
        .trim()
        .replaceAll(' ', '_');

    if (fileUrl.startsWith('data:image/')) {
      try {
        final bytes = base64Decode(fileUrl.split(',').last);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: p.border),
            ),
            title: Text(
              rawTitle,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InteractiveViewer(
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Close', style: TextStyle(color: p.textSecondary)),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor:
                      p.isDark ? const Color(0xFF061018) : Colors.white,
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final ext = _extFromDataUri(fileUrl);
                 await FilePicker.saveFile(
                    fileName: '${safeBase.isEmpty ? 'resource' : safeBase}.$ext',
                    bytes: bytes,
                  );
                  _showSnack('Saved image to device.');
                },
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('Save'),
              ),
            ],
          ),
        );
      } catch (e) {
        _showSnack('Could not open image: $e', isError: true);
      }
      return;
    }

    if (fileUrl.startsWith('data:')) {
      try {
        final bytes = base64Decode(fileUrl.split(',').last);
        final ext = _extFromDataUri(fileUrl);
        final savedUri = await FilePicker.saveFile(
          fileName: '${safeBase.isEmpty ? 'eleesa_doc' : safeBase}.$ext',
          bytes: bytes,
        );
        if (savedUri != null) {
          _showSnack('Saved $rawTitle.$ext to your phone.');
        }
      } catch (e) {
        _showSnack('Could not save file: $e', isError: true);
      }
      return;
    }

    if (fileUrl.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: fileUrl));
      _showSnack('Copied resource link to clipboard.');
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
        final coral =
            p.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            title: Text(
              'Engineering Lab & Research Grid',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              IconButton(
                icon: Icon(Icons.refresh_rounded, color: accent),
                tooltip: 'Sync Wave 3 Grid',
                onPressed: _loadAllWave3,
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: accent,
              indicatorWeight: 3,
              labelColor: accent,
              unselectedLabelColor: p.textSecondary,
              isScrollable: false,
              labelStyle:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              tabs: const [
                Tab(
                    icon: Icon(Icons.folder_copy_rounded, size: 18),
                    text: 'Library'),
                Tab(
                    icon: Icon(Icons.biotech_rounded, size: 18),
                    text: '5 Labs'),
                Tab(
                    icon: Icon(Icons.memory_rounded, size: 18),
                    text: 'Projects'),
                Tab(
                    icon: Icon(Icons.engineering_rounded, size: 18),
                    text: 'Intern'),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: accent,
            foregroundColor:
                p.isDark ? const Color(0xFF061018) : Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Submit Entry',
                style: TextStyle(fontWeight: FontWeight.w700)),
            onPressed: () {
              switch (_tabController.index) {
                case 0:
                  _openResourceDialog(p, accent, emerald);
                  break;
                case 1:
                  _openLabBookingDialog(p, emerald);
                  break;
                case 2:
                  _openProjectDialog(p, violet);
                  break;
                case 3:
                  _openAttachmentDialog(p, amber);
                  break;
              }
            },
          ),
          body: _loading
              ? Center(child: CircularProgressIndicator(color: accent))
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _iconBadge(Icons.wifi_off_rounded, coral,
                                size: 52, iconSize: 28),
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: coral, fontSize: 13),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: p.isDark
                                    ? const Color(0xFF061018)
                                    : Colors.white,
                              ),
                              onPressed: _loadAllWave3,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildResourcesTab(p, accent, emerald, amber),
                        _buildLabsTab(p, accent, emerald, amber, coral),
                        _buildProjectsTab(p, accent, emerald, violet),
                        _buildAttachmentsTab(p, accent, emerald, amber),
                      ],
                    ),
        );
      },
    );
  }

  Widget _buildResourcesTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
  ) {
    final filtered = _selectedLevel == 'ALL'
        ? _resources
        : _resources.where((r) => '${r['level']}' == _selectedLevel).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['ALL', '100', '200', '300', '400'].map((lvl) {
              final selected = _selectedLevel == lvl;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(lvl == 'ALL' ? 'All Levels' : 'Level $lvl'),
                  selected: selected,
                  selectedColor:
                      accent.withValues(alpha: p.isDark ? 0.22 : 0.14),
                  backgroundColor: p.surface,
                  labelStyle: TextStyle(
                    color: selected ? accent : p.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  side: BorderSide(color: selected ? accent : p.border),
                  onSelected: (_) => setState(() => _selectedLevel = lvl),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _emptyCard(
            p: p,
            icon: Icons.folder_open_rounded,
            color: accent,
            title: 'No Study Resources Found',
            message: 'No study resources matched Level $_selectedLevel.',
          )
        else
          ...filtered.map((item) {
            final isPending =
                '${item['status']}'.toLowerCase() == 'pending';
            final fileUrl = '${item['file_url'] ?? ''}'.trim();
            final isDeviceImage = fileUrl.startsWith('data:image/');
            final isDeviceDoc =
                fileUrl.startsWith('data:') && !isDeviceImage;

            return _themeCard(
              p: p,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _iconBadge(
                        isDeviceImage
                            ? Icons.image_rounded
                            : (isDeviceDoc
                                ? Icons.picture_as_pdf_rounded
                                : Icons.menu_book_rounded),
                        accent,
                        size: 36,
                        iconSize: 19,
                      ),
                      const SizedBox(width: 10),
                      _badge('${item['course_code']}', accent),
                      const SizedBox(width: 6),
                      _badge('${item['category']}', amber),
                      const Spacer(),
                      if (isPending)
                        _badge('PENDING', amber)
                      else
                        _badge('LVL ${item['level']}', emerald),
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
                  if ('${item['description']}'.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${item['description']}',
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'By ${item['uploaded_by']} (${item['uploader_role']})',
                          style:
                              TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      if (fileUrl.isNotEmpty)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                                color: accent.withValues(alpha: 0.55)),
                            foregroundColor: accent,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () =>
                              _handleResourceAction(p, accent, item),
                          icon: Icon(
                            isDeviceImage
                                ? Icons.visibility_rounded
                                : (isDeviceDoc
                                    ? Icons.download_rounded
                                    : Icons.link_rounded),
                            size: 15,
                          ),
                          label: Text(
                            isDeviceImage
                                ? 'View'
                                : (isDeviceDoc ? 'Save File' : 'Copy Link'),
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      if (isPending && _isStaffOrAdmin) ...[
                        const SizedBox(width: 6),
                        TextButton.icon(
                          onPressed: () =>
                              _approveResource(item['resource_id']),
                          icon: Icon(Icons.check_circle_rounded,
                              size: 16, color: emerald),
                          label: Text('Approve',
                              style: TextStyle(
                                  color: emerald,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Future<void> _approveResource(dynamic id) async {
    try {
      await http.patch(
        Uri.parse('$_baseUrl/api/wave3/resources/$id/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'status': 'approved'}),
      );
      _showSnack('Resource approved and published.');
      _loadAllWave3();
    } catch (e) {
      _showSnack('Failed to approve resource: $e', isError: true);
    }
  }

  Widget _buildLabsTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
    Color coral,
  ) {
    final labs = <String>{
      'ALL',
      ..._equipment.map((e) => '${e['lab_name']}')
    }.toList();
    final visibleEquipment = _selectedLab == 'ALL'
        ? _equipment
        : _equipment.where((e) => '${e['lab_name']}' == _selectedLab).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: labs.map((lab) {
              final selected = _selectedLab == lab;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                      lab == 'ALL' ? 'All 5 Labs' : lab.replaceAll(' Lab', '')),
                  selected: selected,
                  selectedColor:
                      emerald.withValues(alpha: p.isDark ? 0.22 : 0.14),
                  backgroundColor: p.surface,
                  labelStyle: TextStyle(
                    color: selected ? emerald : p.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  side: BorderSide(color: selected ? emerald : p.border),
                  onSelected: (_) => setState(() => _selectedLab = lab),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'LABORATORY EQUIPMENT INVENTORY (${visibleEquipment.length})',
          style: TextStyle(
            color: emerald,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        ...visibleEquipment.map((eq) {
          final status = '${eq['status']}';
          final statusColor = status == 'Available'
              ? emerald
              : (status == 'In Use' ? amber : coral);
          return _themeCard(
            p: p,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _iconBadge(Icons.biotech_rounded, statusColor,
                    size: 42, iconSize: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${eq['lab_name']}',
                              style: TextStyle(
                                color: accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _badge('$status • Qty ${eq['quantity']}', statusColor),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${eq['equipment_name']} (${eq['model_code']})',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${eq['specs']}',
                        style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 16),
        Text(
          'RECENT BENCH & EQUIPMENT BOOKINGS (${_bookings.length})',
          style: TextStyle(
            color: accent,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        if (_bookings.isEmpty)
          _emptyCard(
            p: p,
            icon: Icons.event_available_rounded,
            color: emerald,
            title: 'No Bench Bookings Yet',
            message:
                'No lab bookings queued yet. Tap Submit Entry to reserve a bench.',
          )
        else
          ..._bookings.map((bk) {
            final st = '${bk['status']}';
            final stColor = st == 'Approved'
                ? emerald
                : (st == 'Rejected' ? coral : amber);
            return _themeCard(
              p: p,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _iconBadge(Icons.event_note_rounded, stColor,
                          size: 36, iconSize: 19),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${bk['lab_name']}',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _badge(st.toUpperCase(), stColor),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Equipment: ${bk['equipment_name']} • ${bk['booking_date']} (${bk['time_slot']})',
                    style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'By ${bk['student_name']} • ${bk['purpose']}',
                    style: TextStyle(color: p.textSecondary, fontSize: 12),
                  ),
                  if (st == 'Pending' && _isStaffOrAdmin) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () =>
                              _updateBooking(bk['booking_id'], 'Rejected'),
                          child: Text('Decline',
                              style: TextStyle(
                                  color: coral, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: emerald,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () =>
                              _updateBooking(bk['booking_id'], 'Approved'),
                          child: const Text('Approve Slot',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  Future<void> _updateBooking(dynamic id, String status) async {
    try {
      await http.patch(
        Uri.parse('$_baseUrl/api/wave3/labs/bookings/$id'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'status': status, 'reviewed_by': widget.userName}),
      );
      _showSnack('Lab booking marked $status.');
      _loadAllWave3();
    } catch (e) {
      _showSnack('Booking update failed: $e', isError: true);
    }
  }

  Widget _buildProjectsTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color violet,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: _projects.isEmpty
          ? [
              _emptyCard(
                p: p,
                icon: Icons.memory_rounded,
                color: violet,
                title: 'No Capstone Projects Yet',
                message: 'No research or capstone projects published yet.',
              )
            ]
          : _projects.map((pr) {
              return _themeCard(
                p: p,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _iconBadge(Icons.memory_rounded, violet,
                            size: 36, iconSize: 19),
                        const SizedBox(width: 10),
                        _badge('${pr['category']}', violet),
                        const SizedBox(width: 6),
                        _badge('${pr['academic_year']}', accent),
                        const Spacer(),
                        _badge('${pr['status']}', emerald),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${pr['title']}',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${pr['abstract']}',
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Team: ${pr['student_names']}  •  Supervisor: ${pr['supervisor_name']}',
                      style: TextStyle(
                        color: violet,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
    );
  }

  Widget _buildAttachmentsTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: _attachments.isEmpty
          ? [
              _emptyCard(
                p: p,
                icon: Icons.engineering_rounded,
                color: amber,
                title: 'No Attachments Listed',
                message: 'No industrial attachment placements listed yet.',
              )
            ]
          : _attachments.map((at) {
              final hasStudent =
                  '${at['student_name'] ?? ''}'.trim().isNotEmpty;
              final badgeColor = hasStudent ? emerald : amber;
              return _themeCard(
                p: p,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _iconBadge(Icons.apartment_rounded, badgeColor,
                            size: 38, iconSize: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${at['company_name']}',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _badge('${at['status']}', badgeColor),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${at['role_title']} • ${at['sector']} • ${at['location']} (${at['duration']})',
                      style: TextStyle(
                        color: accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if ('${at['logbook_summary']}'.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${at['logbook_summary']}',
                        style: TextStyle(color: p.textSecondary, fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      hasStudent
                          ? 'Assigned Student: ${at['student_name']} (Level ${at['level']})'
                          : 'Supervisor Contact: ${at['supervisor_contact']}',
                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              );
            }).toList(),
    );
  }

  void _openResourceDialog(EleesaPalette p, Color accent, Color emerald) {
    final titleCtrl = TextEditingController();
    final codeCtrl = TextEditingController(text: 'EL 351');
    final urlCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String level = widget.userLevel.isNotEmpty ? widget.userLevel : '300';
    String category = 'Lecture Notes';
    String? pickedFileName;
    String? pickedFileDataUri;
    bool uploading = false;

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
              _iconBadge(Icons.upload_file_rounded, accent,
                  size: 36, iconSize: 20),
              const SizedBox(width: 10),
              Text('Upload Study Resource',
                  style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Phone File Picker Button
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: emerald.withValues(alpha: 0.14),
                    foregroundColor: emerald,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: emerald.withValues(alpha: 0.5)),
                    ),
                  ),
                  onPressed: uploading
                      ? null
                      : () async {
                         final files = await FilePicker.pickFiles(
                         type: FileType.custom,
                         allowedExtensions: const [
                           'pdf',
                           'doc',
                           'docx',
                           'ppt',
                           'pptx',
                           'png',
                           'jpg',
                           'jpeg',
                         ],
                       );
                       if (files.isEmpty) return;
                       final file = files.first;
                       final Uint8List bytes = await file.readAsBytes();
                       if (bytes.isEmpty) {
                         _showSnack('Could not read selected file.',
                             isError: true);
                         return;
                       }
                          if (bytes.lengthInBytes > 8 * 1024 * 1024) {
                            _showSnack(
                                'File is larger than 8 MB. Please pick a smaller PDF or share a Drive link.',
                                isError: true);
                            return;
                          }
                          final mime = _mimeForExtension(file.extension);
                          setDialogState(() {
                            pickedFileName = file.name;
                            pickedFileDataUri =
                                'data:$mime;base64,${base64Encode(bytes)}';
                            urlCtrl.clear();
                            if (titleCtrl.text.trim().isEmpty) {
                              titleCtrl.text = file.name
                                  .replaceAll(RegExp(r'\.[^.]+$'), '')
                                  .replaceAll('_', ' ');
                            }
                          });
                        },
                  icon: const Icon(Icons.attach_file_rounded, size: 19),
                  label: Text(
                    pickedFileName == null
                        ? 'Choose File from Phone (PDF, DOC, Image)'
                        : 'Change Selected File',
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                if (pickedFileName != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: emerald.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_rounded,
                            color: emerald, size: 17),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pickedFileName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setDialogState(() {
                            pickedFileName = null;
                            pickedFileDataUri = null;
                          }),
                          child: Icon(Icons.close_rounded,
                              color: p.textSecondary, size: 18),
                        ),
                      ],
                    ),
                  ),
                ],
                _inputField(p, titleCtrl, 'Document Title'),
                _inputField(p, codeCtrl, 'Course Code (e.g. EL 353)'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  dropdownColor: p.surface,
                  style: TextStyle(
                      color: p.textPrimary, fontWeight: FontWeight.w600),
                  decoration: _dropdownDeco(p, 'Academic Level'),
                  items: ['100', '200', '300', '400']
                      .map((l) =>
                          DropdownMenuItem(value: l, child: Text('Level $l')))
                      .toList(),
                  onChanged: (v) => level = v ?? '300',
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: p.surface,
                  style: TextStyle(
                      color: p.textPrimary, fontWeight: FontWeight.w600),
                  decoration: _dropdownDeco(p, 'Category'),
                  items: [
                    'Lecture Notes',
                    'Past Questions',
                    'Lab Manual',
                    'Tutorial Sheet'
                  ]
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => category = v ?? 'Lecture Notes',
                ),
                if (pickedFileDataUri == null)
                  _inputField(p, urlCtrl, 'Or paste Drive / Web Link'),
                _inputField(p, descCtrl, 'Summary / Topics Covered'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: uploading ? null : () => Navigator.pop(ctx),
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
              onPressed: uploading
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().isEmpty) return;
                      setDialogState(() => uploading = true);
                      final finalFilePayload =
                          pickedFileDataUri ?? urlCtrl.text.trim();
                      try {
                        await http.post(
                          Uri.parse('$_baseUrl/api/wave3/resources'),
                          headers: {'Content-Type': 'application/json'},
                          body: jsonEncode({
                            'title': titleCtrl.text.trim(),
                            'course_code': codeCtrl.text.trim(),
                            'level': level,
                            'category': category,
                            'file_url': finalFilePayload,
                            'description': descCtrl.text.trim(),
                            'uploaded_by': widget.userName,
                            'uploader_role': widget.userRole,
                          }),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        _showSnack(_isStaffOrAdmin
                            ? 'Resource published to library.'
                            : 'Resource submitted for lecturer approval.');
                        _loadAllWave3();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => uploading = false);
                        }
                        _showSnack('Upload failed: $e', isError: true);
                      }
                    },
              child: Text(
                uploading ? 'Uploading...' : 'Submit',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openLabBookingDialog(EleesaPalette p, Color emerald) {
    String selectedLab = 'Power Systems & High Voltage Lab';
    final eqCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: '2026-11-25');
    final slotCtrl = TextEditingController(text: '02:00 PM – 04:00 PM');
    final purposeCtrl = TextEditingController();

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
            _iconBadge(Icons.biotech_rounded, emerald, size: 36, iconSize: 20),
            const SizedBox(width: 10),
            Text('Reserve Laboratory Bench',
                style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedLab,
                isExpanded: true,
                dropdownColor: p.surface,
                style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
                decoration: _dropdownDeco(p, 'Laboratory'),
                items: const [
                  'Power Systems & High Voltage Lab',
                  'Electrical Machines & Drives Lab',
                  'Analog & Digital Electronics Lab',
                  'Control Systems & Instrumentation Lab',
                  'Telecommunications & Microwave Lab',
                ]
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (v) => selectedLab = v ?? selectedLab,
              ),
              _inputField(p, eqCtrl, 'Equipment / Bench (optional)'),
              _inputField(p, dateCtrl, 'Date (YYYY-MM-DD)'),
              _inputField(p, slotCtrl, 'Time Window'),
              _inputField(p, purposeCtrl, 'Experiment / Project Purpose'),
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
              if (purposeCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await http.post(
                Uri.parse('$_baseUrl/api/wave3/labs/book'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'lab_name': selectedLab,
                  'equipment_name': eqCtrl.text.trim(),
                  'student_name': widget.userName,
                  'student_email': widget.userEmail,
                  'booking_date': dateCtrl.text.trim(),
                  'time_slot': slotCtrl.text.trim(),
                  'purpose': purposeCtrl.text.trim(),
                }),
              );
              _showSnack('Lab booking request sent to coordinator.');
              _loadAllWave3();
            },
            child: const Text('Request Slot',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _openProjectDialog(EleesaPalette p, Color violet) {
    final titleCtrl = TextEditingController();
    final teamCtrl = TextEditingController(text: widget.userName);
    final supCtrl = TextEditingController(text: 'Prof. J. K. Gyimah');
    final absCtrl = TextEditingController();
    String category = 'Power & Smart Grid';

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
            _iconBadge(Icons.memory_rounded, violet, size: 36, iconSize: 20),
            const SizedBox(width: 10),
            Text('Propose Final-Year Project',
                style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _inputField(p, titleCtrl, 'Project Title'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                dropdownColor: p.surface,
                style: TextStyle(
                    color: p.textPrimary, fontWeight: FontWeight.w600),
                decoration: _dropdownDeco(p, 'Research Track'),
                items: [
                  'Power & Smart Grid',
                  'Renewable Energy',
                  'Industrial Automation',
                  'Embedded & IoT',
                  'Electrical Machines',
                ]
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => category = v ?? category,
              ),
              _inputField(p, teamCtrl, 'Student Team Members'),
              _inputField(p, supCtrl, 'Proposed Supervisor'),
              _inputField(p, absCtrl, 'Problem Statement & Abstract'),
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
              backgroundColor: violet,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty || absCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx);
              await http.post(
                Uri.parse('$_baseUrl/api/wave3/projects'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'title': titleCtrl.text.trim(),
                  'category': category,
                  'student_names': teamCtrl.text.trim(),
                  'supervisor_name': supCtrl.text.trim(),
                  'abstract': absCtrl.text.trim(),
                }),
              );
              _showSnack('Project topic submitted.');
              _loadAllWave3();
            },
            child: const Text('Submit Topic',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _openAttachmentDialog(EleesaPalette p, Color amber) {
    final companyCtrl = TextEditingController();
    final locationCtrl = TextEditingController(text: 'Takoradi, Western Region');
    final roleCtrl =
        TextEditingController(text: 'Electrical Engineering Intern');
    final summaryCtrl = TextEditingController();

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
            _iconBadge(Icons.engineering_rounded, amber,
                size: 36, iconSize: 20),
            const SizedBox(width: 10),
            Text('Log Industrial Attachment',
                style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _inputField(p, companyCtrl, 'Host Company / Substation'),
              _inputField(p, locationCtrl, 'City / Region'),
              _inputField(p, roleCtrl, 'Unit / Internship Role'),
              _inputField(p, summaryCtrl, 'Weekly Scope / Logbook Notes'),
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
              backgroundColor: amber,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (companyCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await http.post(
                Uri.parse('$_baseUrl/api/wave3/attachments'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'company_name': companyCtrl.text.trim(),
                  'location': locationCtrl.text.trim(),
                  'student_name': widget.userName,
                  'student_email': widget.userEmail,
                  'level': widget.userLevel,
                  'role_title': roleCtrl.text.trim(),
                  'logbook_summary': summaryCtrl.text.trim(),
                }),
              );
              _showSnack('Industrial attachment placement recorded.');
              _loadAllWave3();
            },
            child: const Text('Save Placement',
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

  Widget _inputField(
      EleesaPalette p, TextEditingController ctrl, String hint) {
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

  Widget _themeCard({required EleesaPalette p, required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: child,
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
    return _themeCard(
      p: p,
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

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}