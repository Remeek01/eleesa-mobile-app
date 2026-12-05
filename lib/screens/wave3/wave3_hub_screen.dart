import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../theme/theme_controller.dart';
import '../../widgets/content_owner_actions.dart';

typedef JsonMap = Map<String, dynamic>;

class Wave3HubScreen extends StatefulWidget {
  final int initialTabIndex;
  final String userRole;
  final String userName;
  final String userEmail;
  final String userLevel;
  final Color accentColor;
  final String authToken;

  const Wave3HubScreen({
    super.key,
    this.initialTabIndex = 0,
    this.userRole = 'student',
    this.userName = 'Maxwell Amoah',
    this.userEmail = '',
    this.userLevel = '300',
    this.accentColor = const Color(0xFF00E5FF),
    this.authToken = '',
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

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (widget.authToken.trim().isNotEmpty)
          'Authorization': 'Bearer ${widget.authToken.trim()}',
      };

  bool get _isStaffOrAdmin {
    final r = widget.userRole.toLowerCase().trim();
    return r == 'lecturer' ||
        r == 'hod' ||
        r == 'hod_admin' ||
        r == 'hodadmin' ||
        r == 'admin' ||
        r == 'executive';
  }

  bool get _isHodRole {
    final r = widget.userRole.toLowerCase().trim();
    return r == 'hod' || r == 'hod_admin' || r == 'hodadmin' || r == 'admin';
  }

  bool _canManageWave3({
    String ownerEmail = '',
    String ownerName = '',
    bool allowAllStaff = false,
  }) {
    if (_isHodRole) return true;
    if (allowAllStaff && _isStaffOrAdmin) return true;
    final myEmail = widget.userEmail.trim().toLowerCase();
    final itemEmail = ownerEmail.trim().toLowerCase();
    if (myEmail.isNotEmpty && itemEmail.isNotEmpty && myEmail == itemEmail) {
      return true;
    }
    final myName = widget.userName.trim().toLowerCase();
    final itemName = ownerName.trim().toLowerCase();
    if (myName.isNotEmpty &&
        itemName.isNotEmpty &&
        (itemName == myName || itemName.contains(myName))) {
      return true;
    }
    return false;
  }

  Map<String, dynamic> get _requesterPayload => {
        'user_email': widget.userEmail,
        'user_name': widget.userName,
        'user_role': widget.userRole,
      };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAllWave3();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllWave3() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resQuery = _isStaffOrAdmin
          ? '$_baseUrl/api/wave3/resources?includePending=true'
          : '$_baseUrl/api/wave3/resources';
      final responses = await Future.wait([
        http.get(Uri.parse(resQuery), headers: _headers),
        http.get(Uri.parse('$_baseUrl/api/wave3/labs'), headers: _headers),
        http.get(Uri.parse('$_baseUrl/api/wave3/projects'), headers: _headers),
        http.get(
          Uri.parse('$_baseUrl/api/wave3/attachments'),
          headers: _headers,
        ),
      ]);

      for (final response in responses) {
        if (response.statusCode >= 400) {
          throw Exception('Backend returned HTTP ${response.statusCode}');
        }
      }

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

  Future<void> _deleteWave3Record(
    String segment,
    dynamic id,
    String label,
  ) async {
    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/api/wave3/$segment/$id'),
        headers: _headers,
        body: jsonEncode(_requesterPayload),
      );
      if (res.statusCode >= 400) {
        final data = jsonDecode(res.body);
        _showSnack(
          data['message'] ?? 'Could not delete $label.',
          isError: true,
        );
        return;
      }
      _showSnack('$label deleted.');
      _loadAllWave3();
    } catch (e) {
      _showSnack('Delete failed: $e', isError: true);
    }
  }

  Future<Uint8List?> _readPickedBytes(PlatformFile file) async {
    final bytes = await file.xFile.readAsBytes();
    if (bytes.isNotEmpty) return bytes;
    if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
      final diskFile = File(file.path!);
      if (await diskFile.exists()) {
        return diskFile.readAsBytes();
      }
    }
    return null;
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

  Future<void> _handleFileOrLinkAction(
    EleesaPalette p,
    Color accent,
    String rawTitle,
    String fileUrl,
  ) async {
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
                  final targetName =
                      '${safeBase.isEmpty ? 'resource' : safeBase}.$ext';
                  final savedUri = await FilePicker.saveFile(
                    dialogTitle: 'Save $targetName',
                    fileName: targetName,
                    bytes: bytes,
                  );
                  if (savedUri != null) {
                    _showSnack('Saved image to device.');
                  }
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
        final targetName =
            '${safeBase.isEmpty ? 'eleesa_doc' : safeBase}.$ext';
        final savedUri = await FilePicker.saveFile(
          dialogTitle: 'Save $targetName',
          fileName: targetName,
          bytes: bytes,
        );
        if (savedUri != null) {
          _showSnack('Saved $rawTitle.$ext to your device.');
        }
      } catch (e) {
        _showSnack('Could not save file: $e', isError: true);
      }
      return;
    }

    if (fileUrl.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: fileUrl));
      _showSnack('Copied link to clipboard.');
    }
  }

  Widget? _buildFab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color violet,
    Color amber,
  ) {
    final tab = _tabController.index;
    if (tab == 3 && !_isStaffOrAdmin) {
      return null;
    }

    String label = 'Submit Entry';
    IconData icon = Icons.add_rounded;
    Color bg = accent;

    if (tab == 0) {
      label = 'Upload Resource';
      icon = Icons.upload_file_rounded;
      bg = accent;
    } else if (tab == 1) {
      label = 'Book Lab Bench';
      icon = Icons.biotech_rounded;
      bg = emerald;
    } else if (tab == 2) {
      label = _isStaffOrAdmin ? 'Upload Past Project' : 'Upload Project';
      icon = Icons.memory_rounded;
      bg = violet;
    } else if (tab == 3) {
      label = 'Post Internship';
      icon = Icons.engineering_rounded;
      bg = amber;
    }

    return FloatingActionButton.extended(
      backgroundColor: bg,
      foregroundColor: p.isDark ? const Color(0xFF061018) : Colors.white,
      icon: Icon(icon),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      onPressed: () {
        switch (tab) {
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
            _openPostInternshipDialog(p, amber, emerald);
            break;
        }
      },
    );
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
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _loadAllWave3,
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
                  text: 'Library',
                ),
                Tab(
                  icon: Icon(Icons.biotech_rounded, size: 18),
                  text: '5 Labs',
                ),
                Tab(
                  icon: Icon(Icons.memory_rounded, size: 18),
                  text: 'Projects',
                ),
                Tab(
                  icon: Icon(Icons.engineering_rounded, size: 18),
                  text: 'Intern',
                ),
              ],
            ),
          ),
          floatingActionButton: _buildFab(p, accent, emerald, violet, amber),
          body: _loading
              ? Center(child: CircularProgressIndicator(color: accent))
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            EleesaColoredIcon(
                              Icons.wifi_off_rounded,
                              color: coral,
                              size: 52,
                              iconSize: 28,
                            ),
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

  // ==================== 1. LIBRARY TAB ====================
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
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
            final isPending = '${item['status']}'.toLowerCase() == 'pending';
            final fileUrl = '${item['file_url'] ?? ''}'.trim();
            final isDeviceImage = fileUrl.startsWith('data:image/');
            final isDeviceDoc = fileUrl.startsWith('data:') && !isDeviceImage;

            return _themeCard(
              p: p,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      EleesaColoredIcon(
                        isDeviceImage
                            ? Icons.image_rounded
                            : (isDeviceDoc
                                ? Icons.picture_as_pdf_rounded
                                : Icons.menu_book_rounded),
                        color: isDeviceDoc
                            ? EleesaIconColors.coral
                            : (isDeviceImage ? EleesaIconColors.violet : accent),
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
                      ContentOwnerActions(
                        canManage: _canManageWave3(
                          ownerEmail: '${item['uploader_email'] ?? ''}',
                          ownerName: '${item['uploaded_by'] ?? ''}',
                        ),
                        itemLabel: 'resource',
                        iconColor: p.textSecondary,
                        onEdit: () => _openEditResourceDialog(p, accent, item),
                        onDelete: () => _deleteWave3Record(
                          'resources',
                          item['resource_id'],
                          'Resource',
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
                              color: accent.withValues(alpha: 0.55),
                            ),
                            foregroundColor: accent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _handleFileOrLinkAction(
                            p,
                            accent,
                            '${item['title'] ?? 'eleesa_resource'}',
                            fileUrl,
                          ),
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
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      if (isPending && _isStaffOrAdmin) ...[
                        const SizedBox(width: 6),
                        TextButton.icon(
                          onPressed: () =>
                              _approveResource(item['resource_id']),
                          icon: Icon(
                            Icons.check_circle_rounded,
                            size: 16,
                            color: emerald,
                          ),
                          label: Text(
                            'Approve',
                            style: TextStyle(
                              color: emerald,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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
      final res = await http.patch(
        Uri.parse('$_baseUrl/api/wave3/resources/$id/status'),
        headers: _headers,
        body: jsonEncode({'status': 'approved'}),
      );
      if (res.statusCode >= 400) {
        _showSnack(
          'Server rejected approval (${res.statusCode}).',
          isError: true,
        );
        return;
      }
      _showSnack('Resource approved and published.');
      _loadAllWave3();
    } catch (e) {
      _showSnack('Failed to approve resource: $e', isError: true);
    }
  }

  // ==================== 2. 5 LABS TAB ====================
  Widget _buildLabsTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
    Color coral,
  ) {
    final labs = <String>{
      'ALL',
      ..._equipment.map((e) => '${e['lab_name']}'),
    }.toList();
    final visibleEquipment = _selectedLab == 'ALL'
        ? _equipment
        : _equipment.where((e) => '${e['lab_name']}' == _selectedLab).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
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
                    lab == 'ALL' ? 'All 5 Labs' : lab.replaceAll(' Lab', ''),
                  ),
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
                EleesaColoredIcon(
                  Icons.biotech_rounded,
                  color: statusColor,
                  size: 42,
                  iconSize: 22,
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
                              '${eq['lab_name']}',
                              style: TextStyle(
                                color: accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _badge(
                            '$status \u2022 Qty ${eq['quantity']}',
                            statusColor,
                          ),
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
                'No lab bookings queued yet. Tap Book Lab Bench to reserve a bench.',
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
                      EleesaColoredIcon(
                        Icons.event_note_rounded,
                        color: stColor,
                        size: 36,
                        iconSize: 19,
                      ),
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
                      ContentOwnerActions(
                        canManage: _canManageWave3(
                          ownerEmail: '${bk['student_email'] ?? ''}',
                          ownerName: '${bk['student_name'] ?? ''}',
                        ),
                        itemLabel: 'lab booking',
                        iconColor: p.textSecondary,
                        onEdit: () => _openEditBookingDialog(p, emerald, bk),
                        onDelete: () => _deleteWave3Record(
                          'labs/bookings',
                          bk['booking_id'],
                          'Lab booking',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Equipment: ${bk['equipment_name']} \u2022 ${bk['booking_date']} (${bk['time_slot']})',
                    style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'By ${bk['student_name']} \u2022 ${bk['purpose']}',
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
                          child: Text(
                            'Decline',
                            style: TextStyle(
                              color: coral,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: emerald,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () =>
                              _updateBooking(bk['booking_id'], 'Approved'),
                          child: const Text(
                            'Approve Slot',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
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
      final res = await http.patch(
        Uri.parse('$_baseUrl/api/wave3/labs/bookings/$id'),
        headers: _headers,
        body: jsonEncode({'status': status, 'reviewed_by': widget.userName}),
      );
      if (res.statusCode >= 400) {
        _showSnack(
          'Booking update failed (${res.statusCode}).',
          isError: true,
        );
        return;
      }
      _showSnack('Lab booking marked $status.');
      _loadAllWave3();
    } catch (e) {
      _showSnack('Booking update failed: $e', isError: true);
    }
  }

  // ==================== 3. PROJECTS TAB ====================
  Widget _buildProjectsTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color violet,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: _projects.isEmpty
          ? [
              _emptyCard(
                p: p,
                icon: Icons.memory_rounded,
                color: violet,
                title: 'No Capstone Projects Yet',
                message: 'Tap the button below to upload or propose a project.',
              ),
            ]
          : _projects.map((pr) {
              final fileUrl = '${pr['file_url'] ?? ''}'.trim();
              final isDeviceDoc = fileUrl.startsWith('data:');

              return _themeCard(
                p: p,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        EleesaColoredIcon(
                          Icons.memory_rounded,
                          color: violet,
                          secondaryColor: EleesaIconColors.cyan,
                          size: 36,
                          iconSize: 19,
                        ),
                        const SizedBox(width: 10),
                        _badge('${pr['category']}', violet),
                        const SizedBox(width: 6),
                        _badge('${pr['academic_year'] ?? '2025/2026'}', accent),
                        const Spacer(),
                        _badge('${pr['status'] ?? 'Published'}', emerald),
                        ContentOwnerActions(
                          canManage: _canManageWave3(
                            ownerEmail: '${pr['uploaded_by_email'] ?? ''}',
                            ownerName:
                                '${pr['student_names'] ?? ''} ${pr['supervisor_name'] ?? ''}',
                          ),
                          itemLabel: 'project',
                          iconColor: p.textSecondary,
                          onEdit: () => _openEditProjectDialog(p, violet, pr),
                          onDelete: () => _deleteWave3Record(
                            'projects',
                            pr['project_id'],
                            'Project',
                          ),
                        ),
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Team: ${pr['student_names']}  \u2022  Supervisor: ${pr['supervisor_name']}',
                            style: TextStyle(
                              color: violet,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (fileUrl.isNotEmpty)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: violet),
                              foregroundColor: violet,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => _handleFileOrLinkAction(
                              p,
                              violet,
                              '${pr['title'] ?? 'eleesa_project'}',
                              fileUrl,
                            ),
                            icon: Icon(
                              isDeviceDoc
                                  ? Icons.download_rounded
                                  : Icons.link_rounded,
                              size: 15,
                            ),
                            label: Text(
                              isDeviceDoc ? 'Save PDF' : 'Open Link',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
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

  // ==================== 4. INTERNSHIPS TAB ====================
  Widget _buildAttachmentsTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: (_isStaffOrAdmin ? amber : emerald).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: (_isStaffOrAdmin ? amber : emerald).withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              EleesaColoredIcon(
                _isStaffOrAdmin
                    ? Icons.upload_file_rounded
                    : Icons.work_history_rounded,
                color: _isStaffOrAdmin ? amber : emerald,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _isStaffOrAdmin
                      ? 'Faculty / HoD Mode: Tap "Post Internship" below to upload placement links, forms, or PDFs for students.'
                      : 'Student Internship Portal: Review approved industry placements below and tap "Review & Apply".',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_attachments.isEmpty)
          _emptyCard(
            p: p,
            icon: Icons.engineering_rounded,
            color: amber,
            title: 'No Internship Placements Listed',
            message: _isStaffOrAdmin
                ? 'Tap "Post Internship" below to publish an attachment slot.'
                : 'No open industrial attachment placements posted by faculty yet.',
          )
        else
          ..._attachments.map((at) {
            final assignedStudent = '${at['student_name'] ?? ''}'.trim();
            final hasStudent = assignedStudent.isNotEmpty;
            final formUrl =
                '${at['file_url'] ?? at['application_url'] ?? ''}'.trim();
            final isDeviceDoc = formUrl.startsWith('data:');
            final badgeColor = hasStudent ? emerald : amber;

            return _themeCard(
              p: p,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      EleesaColoredIcon(
                        Icons.apartment_rounded,
                        color: badgeColor,
                        secondaryColor: EleesaIconColors.cyan,
                        size: 38,
                        iconSize: 20,
                      ),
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
                      _badge(
                        hasStudent ? 'ASSIGNED' : '${at['status'] ?? 'OPEN'}',
                        badgeColor,
                      ),
                      ContentOwnerActions(
                        canManage: _canManageWave3(
                          ownerEmail:
                              '${at['student_email'] ?? at['posted_by_email'] ?? ''}',
                          ownerName:
                              '${at['student_name'] ?? at['posted_by_name'] ?? ''}',
                          allowAllStaff: !hasStudent,
                        ),
                        itemLabel: 'internship entry',
                        iconColor: p.textSecondary,
                        onEdit: () => _openEditAttachmentDialog(p, amber, at),
                        onDelete: () => _deleteWave3Record(
                          'attachments',
                          at['attachment_id'],
                          'Internship entry',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${at['role_title']} \u2022 ${at['sector'] ?? 'Power & Engineering'} \u2022 ${at['location']} (${at['duration'] ?? '8\u201312 Weeks'})',
                    style: TextStyle(
                      color: accent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if ('${at['logbook_summary'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${at['logbook_summary']}',
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          hasStudent
                              ? 'Assigned: $assignedStudent (Lvl ${at['level']})'
                              : 'Contact: ${at['supervisor_contact'] ?? 'EEE Attachment Office'}',
                          style:
                              TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      if (formUrl.isNotEmpty) ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: accent),
                            foregroundColor: accent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _handleFileOrLinkAction(
                            p,
                            accent,
                            '${at['company_name']}_internship',
                            formUrl,
                          ),
                          icon: Icon(
                            isDeviceDoc
                                ? Icons.download_rounded
                                : Icons.link_rounded,
                            size: 15,
                          ),
                          label: Text(
                            isDeviceDoc ? 'Form PDF' : 'Portal Link',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (!_isStaffOrAdmin)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: emerald,
                            foregroundColor: const Color(0xFF061018),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () =>
                              _openReviewAndApplyDialog(p, emerald, accent, at),
                          icon: const Icon(Icons.rate_review_rounded, size: 15),
                          label: const Text(
                            'Review & Apply',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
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

  // ==================== EDIT DIALOGS (RESOURCES, BOOKINGS, PROJECTS, INTERNSHIPS) ====================
  Future<void> _openEditResourceDialog(
    EleesaPalette p,
    Color accent,
    JsonMap item,
  ) async {
    final titleCtrl = TextEditingController(text: '${item['title'] ?? ''}');
    final codeCtrl = TextEditingController(text: '${item['course_code'] ?? ''}');
    final descCtrl = TextEditingController(text: '${item['description'] ?? ''}');
    final urlCtrl = TextEditingController(text: '${item['file_url'] ?? ''}');
    const validLevels = ['100', '200', '300', '400'];
    const validCategories = [
      'Lecture Notes',
      'Past Questions',
      'Lab Manual',
      'Tutorial Sheet',
    ];
    String level =
        validLevels.contains('${item['level']}') ? '${item['level']}' : '300';
    String category = validCategories.contains('${item['category']}')
        ? '${item['category']}'
        : 'Lecture Notes';

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.border),
          ),
          title: Text(
            'Edit Study Resource',
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: codeCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Course Code (e.g. EL 351)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  dropdownColor: p.surface,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Level'),
                  items: validLevels
                      .map((l) =>
                          DropdownMenuItem(value: l, child: Text('Level $l')))
                      .toList(),
                  onChanged: (v) => level = v ?? level,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: p.surface,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Category'),
                  items: validCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => category = v ?? category,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Description'),
                ),
                if (!urlCtrl.text.startsWith('data:')) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    style: TextStyle(color: p.textPrimary),
                    decoration: _dropdownDeco(p, 'Resource Link (URL)'),
                  ),
                ],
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
                foregroundColor: const Color(0xFF061018),
              ),
              onPressed: () async {
                final nextTitle = titleCtrl.text.trim();
                final nextCode = codeCtrl.text.trim();
                final nextDesc = descCtrl.text.trim();
                final nextUrl = urlCtrl.text.trim();
                Navigator.pop(ctx);
                try {
                  final res = await http.put(
                    Uri.parse(
                        '$_baseUrl/api/wave3/resources/${item['resource_id']}'),
                    headers: _headers,
                    body: jsonEncode({
                      ..._requesterPayload,
                      'title': nextTitle,
                      'course_code': nextCode,
                      'level': level,
                      'category': category,
                      'description': nextDesc,
                      'file_url': nextUrl,
                    }),
                  );
                  if (res.statusCode >= 400) {
                    final data = jsonDecode(res.body);
                    _showSnack(data['message'] ?? 'Update failed.',
                        isError: true);
                    return;
                  }
                  _showSnack('Resource updated.');
                  _loadAllWave3();
                } catch (e) {
                  _showSnack('Update failed: $e', isError: true);
                }
              },
              child: const Text('Save Changes',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    } finally {
      titleCtrl.dispose();
      codeCtrl.dispose();
      descCtrl.dispose();
      urlCtrl.dispose();
    }
  }

  Future<void> _openEditBookingDialog(
    EleesaPalette p,
    Color emerald,
    JsonMap bk,
  ) async {
    final equipCtrl =
        TextEditingController(text: '${bk['equipment_name'] ?? ''}');
    final dateCtrl = TextEditingController(text: '${bk['booking_date'] ?? ''}');
    final slotCtrl = TextEditingController(text: '${bk['time_slot'] ?? ''}');
    final purposeCtrl = TextEditingController(text: '${bk['purpose'] ?? ''}');

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.border),
          ),
          title: Text(
            'Edit Lab Booking',
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: equipCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Equipment / Bench'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dateCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Date'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: slotCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Time Slot'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: purposeCtrl,
                  maxLines: 2,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Purpose'),
                ),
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
              ),
              onPressed: () async {
                final nextEquip = equipCtrl.text.trim();
                final nextDate = dateCtrl.text.trim();
                final nextSlot = slotCtrl.text.trim();
                final nextPurpose = purposeCtrl.text.trim();
                Navigator.pop(ctx);
                try {
                  final res = await http.put(
                    Uri.parse(
                        '$_baseUrl/api/wave3/labs/bookings/${bk['booking_id']}'),
                    headers: _headers,
                    body: jsonEncode({
                      ..._requesterPayload,
                      'equipment_name': nextEquip,
                      'booking_date': nextDate,
                      'time_slot': nextSlot,
                      'purpose': nextPurpose,
                    }),
                  );
                  if (res.statusCode >= 400) {
                    final data = jsonDecode(res.body);
                    _showSnack(data['message'] ?? 'Update failed.',
                        isError: true);
                    return;
                  }
                  _showSnack('Lab booking updated.');
                  _loadAllWave3();
                } catch (e) {
                  _showSnack('Update failed: $e', isError: true);
                }
              },
              child: const Text('Save Changes',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    } finally {
      equipCtrl.dispose();
      dateCtrl.dispose();
      slotCtrl.dispose();
      purposeCtrl.dispose();
    }
  }

  Future<void> _openEditProjectDialog(
    EleesaPalette p,
    Color violet,
    JsonMap pr,
  ) async {
    final titleCtrl = TextEditingController(text: '${pr['title'] ?? ''}');
    final teamCtrl =
        TextEditingController(text: '${pr['student_names'] ?? ''}');
    final supCtrl =
        TextEditingController(text: '${pr['supervisor_name'] ?? ''}');
    final absCtrl = TextEditingController(text: '${pr['abstract'] ?? ''}');
    final urlCtrl = TextEditingController(text: '${pr['file_url'] ?? ''}');

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.border),
          ),
          title: Text(
            'Edit Project',
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Project Title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: teamCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Team / Student Names'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: supCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Supervisor'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: absCtrl,
                  maxLines: 3,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Abstract'),
                ),
                if (!urlCtrl.text.startsWith('data:')) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    style: TextStyle(color: p.textPrimary),
                    decoration: _dropdownDeco(p, 'Document / Repo URL'),
                  ),
                ],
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
              ),
              onPressed: () async {
                final nextTitle = titleCtrl.text.trim();
                final nextTeam = teamCtrl.text.trim();
                final nextSup = supCtrl.text.trim();
                final nextAbs = absCtrl.text.trim();
                final nextUrl = urlCtrl.text.trim();
                Navigator.pop(ctx);
                try {
                  final res = await http.put(
                    Uri.parse(
                        '$_baseUrl/api/wave3/projects/${pr['project_id']}'),
                    headers: _headers,
                    body: jsonEncode({
                      ..._requesterPayload,
                      'title': nextTitle,
                      'student_names': nextTeam,
                      'supervisor_name': nextSup,
                      'abstract': nextAbs,
                      'file_url': nextUrl,
                    }),
                  );
                  if (res.statusCode >= 400) {
                    final data = jsonDecode(res.body);
                    _showSnack(data['message'] ?? 'Update failed.',
                        isError: true);
                    return;
                  }
                  _showSnack('Project updated.');
                  _loadAllWave3();
                } catch (e) {
                  _showSnack('Update failed: $e', isError: true);
                }
              },
              child: const Text('Save Changes',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    } finally {
      titleCtrl.dispose();
      teamCtrl.dispose();
      supCtrl.dispose();
      absCtrl.dispose();
      urlCtrl.dispose();
    }
  }

  Future<void> _openEditAttachmentDialog(
    EleesaPalette p,
    Color amber,
    JsonMap at,
  ) async {
    final companyCtrl =
        TextEditingController(text: '${at['company_name'] ?? ''}');
    final roleCtrl = TextEditingController(text: '${at['role_title'] ?? ''}');
    final locCtrl = TextEditingController(text: '${at['location'] ?? ''}');
    final durCtrl = TextEditingController(text: '${at['duration'] ?? ''}');
    final contactCtrl =
        TextEditingController(text: '${at['supervisor_contact'] ?? ''}');
    final summaryCtrl =
        TextEditingController(text: '${at['logbook_summary'] ?? ''}');

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.border),
          ),
          title: Text(
            'Edit Internship Entry',
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: companyCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Company / Organization'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: roleCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Role Title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Location'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: durCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Duration'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contactCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Supervisor / Contact'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: summaryCtrl,
                  maxLines: 3,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _dropdownDeco(p, 'Details / Summary'),
                ),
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
                foregroundColor: const Color(0xFF061018),
              ),
              onPressed: () async {
                final nextCompany = companyCtrl.text.trim();
                final nextRole = roleCtrl.text.trim();
                final nextLoc = locCtrl.text.trim();
                final nextDur = durCtrl.text.trim();
                final nextContact = contactCtrl.text.trim();
                final nextSummary = summaryCtrl.text.trim();
                Navigator.pop(ctx);
                try {
                  final res = await http.put(
                    Uri.parse(
                        '$_baseUrl/api/wave3/attachments/${at['attachment_id']}'),
                    headers: _headers,
                    body: jsonEncode({
                      ..._requesterPayload,
                      'company_name': nextCompany,
                      'role_title': nextRole,
                      'location': nextLoc,
                      'duration': nextDur,
                      'supervisor_contact': nextContact,
                      'logbook_summary': nextSummary,
                    }),
                  );
                  if (res.statusCode >= 400) {
                    final data = jsonDecode(res.body);
                    _showSnack(data['message'] ?? 'Update failed.',
                        isError: true);
                    return;
                  }
                  _showSnack('Internship entry updated.');
                  _loadAllWave3();
                } catch (e) {
                  _showSnack('Update failed: $e', isError: true);
                }
              },
              child: const Text('Save Changes',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    } finally {
      companyCtrl.dispose();
      roleCtrl.dispose();
      locCtrl.dispose();
      durCtrl.dispose();
      contactCtrl.dispose();
      summaryCtrl.dispose();
    }
  }

  Future<void> _openReviewAndApplyDialog(
    EleesaPalette p,
    Color emerald,
    Color accent,
    JsonMap slot,
  ) async {
    final phoneCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool submitting = false;
    final formUrl =
        '${slot['file_url'] ?? slot['application_url'] ?? ''}'.trim();

    try {
      await showDialog<void>(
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
                  Icons.engineering_rounded,
                  color: emerald,
                  size: 36,
                  iconSize: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Review & Apply: ${slot['company_name']}',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 15.5,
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
                  Text(
                    'Role: ${slot['role_title'] ?? 'Electrical Engineering Intern'}',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Location: ${slot['location']} \u2022 Duration: ${slot['duration'] ?? '8\u201312 Weeks'}',
                    style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                  ),
                  if ('${slot['logbook_summary'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: p.canvas,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.border),
                      ),
                      child: Text(
                        '${slot['logbook_summary']}',
                        style: TextStyle(color: p.textPrimary, fontSize: 12.5),
                      ),
                    ),
                  ],
                  if (formUrl.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: accent),
                        foregroundColor: accent,
                      ),
                      onPressed: () => _handleFileOrLinkAction(
                        p,
                        accent,
                        '${slot['company_name']}_form',
                        formUrl,
                      ),
                      icon: Icon(
                        formUrl.startsWith('data:')
                            ? Icons.download_rounded
                            : Icons.open_in_new_rounded,
                        size: 16,
                      ),
                      label: Text(
                        formUrl.startsWith('data:')
                            ? 'Download Official Attachment Form'
                            : 'Copy External Application Link',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  _inputField(p, phoneCtrl, 'Your Phone / WhatsApp Number'),
                  _inputField(
                    p,
                    noteCtrl,
                    'Interest Note / Preferred Unit (e.g. Protection & Substation)',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(ctx),
                child: Text('Close', style: TextStyle(color: p.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: emerald,
                  foregroundColor: const Color(0xFF061018),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: submitting
                    ? null
                    : () async {
                        setDialogState(() => submitting = true);
                        try {
                          final res = await http.post(
                            Uri.parse('$_baseUrl/api/wave3/attachments/apply'),
                            headers: _headers,
                            body: jsonEncode({
                              'attachment_id':
                                  slot['attachment_id'] ?? slot['id'],
                              'company_name': slot['company_name'],
                              'role_title': slot['role_title'],
                              'student_name': widget.userName,
                              'student_email': widget.userEmail,
                              'level': widget.userLevel,
                              'phone': phoneCtrl.text.trim(),
                              'note': noteCtrl.text.trim(),
                            }),
                          );
                          if (res.statusCode >= 400) {
                            throw Exception('Server returned ${res.statusCode}');
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          _showSnack(
                            'Application submitted for ${slot['company_name']}!',
                          );
                          _loadAllWave3();
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() => submitting = false);
                          }
                          _showSnack('Application failed: $e', isError: true);
                        }
                      },
                child: Text(
                  submitting ? 'Submitting...' : 'Submit Application',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
    } finally {
      phoneCtrl.dispose();
      noteCtrl.dispose();
    }
  }

  Future<void> _openPostInternshipDialog(
    EleesaPalette p,
    Color amber,
    Color emerald,
  ) async {
    final companyCtrl = TextEditingController();
    final roleCtrl =
        TextEditingController(text: 'Electrical Engineering Intern');
    final sectorCtrl = TextEditingController(text: 'Power Generation & Grid');
    final locationCtrl = TextEditingController(text: 'Takoradi / Tarkwa');
    final durationCtrl = TextEditingController(text: '8\u201312 Weeks');
    final contactCtrl = TextEditingController();
    final linkCtrl = TextEditingController();
    final summaryCtrl = TextEditingController();
    String? pickedFileName;
    String? pickedFileDataUri;
    bool uploading = false;

    try {
      await showDialog<void>(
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
                  Icons.engineering_rounded,
                  color: amber,
                  secondaryColor: emerald,
                  size: 36,
                  iconSize: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Post Internship Opportunity',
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
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: emerald.withValues(alpha: 0.14),
                      foregroundColor: emerald,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: emerald.withValues(alpha: 0.5)),
                      ),
                    ),
                    onPressed: uploading
                        ? null
                        : () async {
                            try {
                              final result = await FilePicker.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: const [
                                  'pdf',
                                  'doc',
                                  'docx',
                                  'png',
                                  'jpg',
                                  'jpeg',
                                ],
                              );
                              if (result.isEmpty) return;
                              final file = result.first;
                              final bytes = await _readPickedBytes(file);
                              if (bytes == null || bytes.isEmpty) {
                                _showSnack(
                                  'Could not read selected file.',
                                  isError: true,
                                );
                                return;
                              }
                              if (bytes.lengthInBytes > 8 * 1024 * 1024) {
                                _showSnack(
                                  'File exceeds 8 MB. Share a Drive/Portal link instead.',
                                  isError: true,
                                );
                                return;
                              }
                              final mime = _mimeForExtension(file.extension);
                              setDialogState(() {
                                pickedFileName = file.name;
                                pickedFileDataUri =
                                    'data:$mime;base64,${base64Encode(bytes)}';
                                linkCtrl.clear();
                              });
                            } catch (e) {
                              _showSnack(
                                'Could not pick file: $e',
                                isError: true,
                              );
                            }
                          },
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text(
                      pickedFileName == null
                          ? 'Attach Application Form / PDF (Optional)'
                          : 'Change Selected File',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (pickedFileName != null) ...[
                    const SizedBox(height: 8),
                    _pickedFileChip(
                      p: p,
                      color: emerald,
                      fileName: pickedFileName!,
                      onClear: () => setDialogState(() {
                        pickedFileName = null;
                        pickedFileDataUri = null;
                      }),
                    ),
                  ],
                  _inputField(
                    p,
                    companyCtrl,
                    'Host Company (e.g. GRIDCo, ECG, VRA)',
                  ),
                  _inputField(p, roleCtrl, 'Role Title'),
                  _inputField(p, sectorCtrl, 'Engineering Sector'),
                  _inputField(p, locationCtrl, 'City / Substation Location'),
                  _inputField(p, durationCtrl, 'Duration (e.g. 8\u201312 Weeks)'),
                  _inputField(p, contactCtrl, 'Coordinator / HR Contact'),
                  if (pickedFileDataUri == null)
                    _inputField(p, linkCtrl, 'Application Portal / Form URL'),
                  _inputField(
                    p,
                    summaryCtrl,
                    'Eligibility, Required Level & Instructions',
                  ),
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
                  backgroundColor: amber,
                  foregroundColor: const Color(0xFF061018),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: uploading
                    ? null
                    : () async {
                        if (companyCtrl.text.trim().isEmpty) return;
                        setDialogState(() => uploading = true);
                        final finalFormPayload =
                            pickedFileDataUri ?? linkCtrl.text.trim();
                        try {
                          final res = await http.post(
                            Uri.parse('$_baseUrl/api/wave3/attachments'),
                            headers: _headers,
                            body: jsonEncode({
                              'company_name': companyCtrl.text.trim(),
                              'role_title': roleCtrl.text.trim(),
                              'sector': sectorCtrl.text.trim(),
                              'location': locationCtrl.text.trim(),
                              'duration': durationCtrl.text.trim(),
                              'supervisor_contact':
                                  contactCtrl.text.trim().isNotEmpty
                                      ? contactCtrl.text.trim()
                                      : widget.userName,
                              'file_url': finalFormPayload,
                              'logbook_summary': summaryCtrl.text.trim(),
                              'student_name': '',
                              'student_email': '',
                              'posted_by_name': widget.userName,
                              'posted_by_email': widget.userEmail,
                              'level': 'ALL',
                              'status': 'Open',
                            }),
                          );
                          if (res.statusCode >= 400) {
                            throw Exception('Server returned ${res.statusCode}');
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          _showSnack(
                            'Internship placement published to students!',
                          );
                          _loadAllWave3();
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() => uploading = false);
                          }
                          _showSnack(
                            'Failed to post internship: $e',
                            isError: true,
                          );
                        }
                      },
                child: Text(
                  uploading ? 'Publishing...' : 'Publish Slot',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
    } finally {
      companyCtrl.dispose();
      roleCtrl.dispose();
      sectorCtrl.dispose();
      locationCtrl.dispose();
      durationCtrl.dispose();
      contactCtrl.dispose();
      linkCtrl.dispose();
      summaryCtrl.dispose();
    }
  }

  Future<void> _openResourceDialog(
    EleesaPalette p,
    Color accent,
    Color emerald,
  ) async {
    final titleCtrl = TextEditingController();
    final codeCtrl = TextEditingController(text: 'EL 351');
    final urlCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    const validLevels = ['100', '200', '300', '400'];
    String level = validLevels.contains(widget.userLevel.trim())
        ? widget.userLevel.trim()
        : '300';
    String category = 'Lecture Notes';
    String? pickedFileName;
    String? pickedFileDataUri;
    bool uploading = false;

    try {
      await showDialog<void>(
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
                  Icons.upload_file_rounded,
                  color: accent,
                  secondaryColor: emerald,
                  size: 36,
                  iconSize: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  'Upload Study Resource',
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                            try {
                              final result = await FilePicker.pickFiles(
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
                              if (result.isEmpty) return;
                              final file = result.first;
                              final bytes = await _readPickedBytes(file);
                              if (bytes == null || bytes.isEmpty) {
                                _showSnack(
                                  'Could not read selected file.',
                                  isError: true,
                                );
                                return;
                              }
                              if (bytes.lengthInBytes > 8 * 1024 * 1024) {
                                _showSnack(
                                  'File is larger than 8 MB. Please pick a smaller PDF or share a Drive link.',
                                  isError: true,
                                );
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
                            } catch (e) {
                              _showSnack(
                                'Could not pick file: $e',
                                isError: true,
                              );
                            }
                          },
                    icon: const Icon(Icons.attach_file_rounded, size: 19),
                    label: Text(
                      pickedFileName == null
                          ? 'Choose File from Device (PDF, DOC, Image)'
                          : 'Change Selected File',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (pickedFileName != null) ...[
                    const SizedBox(height: 8),
                    _pickedFileChip(
                      p: p,
                      color: emerald,
                      fileName: pickedFileName!,
                      onClear: () => setDialogState(() {
                        pickedFileName = null;
                        pickedFileDataUri = null;
                      }),
                    ),
                  ],
                  _inputField(p, titleCtrl, 'Document Title'),
                  _inputField(p, codeCtrl, 'Course Code (e.g. EL 353)'),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: level,
                    dropdownColor: p.surface,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: _dropdownDeco(p, 'Academic Level'),
                    items: validLevels
                        .map(
                          (l) => DropdownMenuItem(
                            value: l,
                            child: Text('Level $l'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() => level = v);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    dropdownColor: p.surface,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: _dropdownDeco(p, 'Category'),
                    items: const [
                      'Lecture Notes',
                      'Past Questions',
                      'Lab Manual',
                      'Tutorial Sheet',
                    ]
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() => category = v);
                      }
                    },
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
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: uploading
                    ? null
                    : () async {
                        if (titleCtrl.text.trim().isEmpty) return;
                        setDialogState(() => uploading = true);
                        final finalFilePayload =
                            pickedFileDataUri ?? urlCtrl.text.trim();
                        try {
                          final res = await http.post(
                            Uri.parse('$_baseUrl/api/wave3/resources'),
                            headers: _headers,
                            body: jsonEncode({
                              'title': titleCtrl.text.trim(),
                              'course_code': codeCtrl.text.trim(),
                              'level': level,
                              'category': category,
                              'file_url': finalFilePayload,
                              'description': descCtrl.text.trim(),
                              'uploaded_by': widget.userName,
                              'uploader_email': widget.userEmail,
                              'uploader_role': widget.userRole,
                            }),
                          );
                          if (res.statusCode >= 400) {
                            throw Exception('Server returned ${res.statusCode}');
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          _showSnack(
                            _isStaffOrAdmin
                                ? 'Resource published to library.'
                                : 'Resource submitted for lecturer approval.',
                          );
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
    } finally {
      titleCtrl.dispose();
      codeCtrl.dispose();
      urlCtrl.dispose();
      descCtrl.dispose();
    }
  }

  Future<void> _openLabBookingDialog(EleesaPalette p, Color emerald) async {
    String selectedLab = 'Power Systems & High Voltage Lab';
    final eqCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: '2026-12-08');
    final slotCtrl = TextEditingController(text: '02:00 PM \u2013 04:00 PM');
    final purposeCtrl = TextEditingController();

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.border),
          ),
          title: Row(
            children: [
              EleesaColoredIcon(
                Icons.biotech_rounded,
                color: emerald,
                size: 36,
                iconSize: 20,
              ),
              const SizedBox(width: 10),
              Text(
                'Reserve Laboratory Bench',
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
                DropdownButtonFormField<String>(
                  initialValue: selectedLab,
                  isExpanded: true,
                  dropdownColor: p.surface,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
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
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () async {
                if (purposeCtrl.text.trim().isEmpty) return;
                final lab = selectedLab;
                final eq = eqCtrl.text.trim();
                final date = dateCtrl.text.trim();
                final slot = slotCtrl.text.trim();
                final purpose = purposeCtrl.text.trim();
                Navigator.pop(ctx);
                try {
                  final res = await http.post(
                    Uri.parse('$_baseUrl/api/wave3/labs/book'),
                    headers: _headers,
                    body: jsonEncode({
                      'lab_name': lab,
                      'equipment_name': eq,
                      'student_name': widget.userName,
                      'student_email': widget.userEmail,
                      'booking_date': date,
                      'time_slot': slot,
                      'purpose': purpose,
                    }),
                  );
                  if (res.statusCode >= 400) {
                    throw Exception('Server returned ${res.statusCode}');
                  }
                  _showSnack('Lab booking request sent to coordinator.');
                  _loadAllWave3();
                } catch (e) {
                  _showSnack('Lab booking failed: $e', isError: true);
                }
              },
              child: const Text(
                'Request Slot',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    } finally {
      eqCtrl.dispose();
      dateCtrl.dispose();
      slotCtrl.dispose();
      purposeCtrl.dispose();
    }
  }

  Future<void> _openProjectDialog(EleesaPalette p, Color violet) async {
    final titleCtrl = TextEditingController();
    final yearCtrl = TextEditingController(text: '2025/2026');
    final teamCtrl = TextEditingController(text: widget.userName);
    final supCtrl = TextEditingController(text: 'Prof. J. K. Gyimah');
    final linkCtrl = TextEditingController();
    final absCtrl = TextEditingController();
    String category = 'Power & Smart Grid';
    String? pickedFileName;
    String? pickedFileDataUri;
    bool uploading = false;

    try {
      await showDialog<void>(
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
                  Icons.memory_rounded,
                  color: violet,
                  size: 36,
                  iconSize: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _isStaffOrAdmin
                        ? 'Upload Past Project Archive'
                        : 'Upload / Propose Project',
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
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: violet.withValues(alpha: 0.14),
                      foregroundColor: violet,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: violet.withValues(alpha: 0.5)),
                      ),
                    ),
                    onPressed: uploading
                        ? null
                        : () async {
                            try {
                              final result = await FilePicker.pickFiles(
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
                              if (result.isEmpty) return;
                              final file = result.first;
                              final bytes = await _readPickedBytes(file);
                              if (bytes == null || bytes.isEmpty) {
                                _showSnack(
                                  'Could not read selected file.',
                                  isError: true,
                                );
                                return;
                              }
                              if (bytes.lengthInBytes > 8 * 1024 * 1024) {
                                _showSnack(
                                  'File exceeds 8 MB. Share a Drive/GitHub link instead.',
                                  isError: true,
                                );
                                return;
                              }
                              final mime = _mimeForExtension(file.extension);
                              setDialogState(() {
                                pickedFileName = file.name;
                                pickedFileDataUri =
                                    'data:$mime;base64,${base64Encode(bytes)}';
                                linkCtrl.clear();
                                if (titleCtrl.text.trim().isEmpty) {
                                  titleCtrl.text = file.name
                                      .replaceAll(RegExp(r'\.[^.]+$'), '')
                                      .replaceAll('_', ' ');
                                }
                              });
                            } catch (e) {
                              _showSnack(
                                'Could not pick file: $e',
                                isError: true,
                              );
                            }
                          },
                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                    label: Text(
                      pickedFileName == null
                          ? 'Attach Project PDF / Report / Diagram'
                          : 'Change Selected File',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (pickedFileName != null) ...[
                    const SizedBox(height: 8),
                    _pickedFileChip(
                      p: p,
                      color: violet,
                      fileName: pickedFileName!,
                      onClear: () => setDialogState(() {
                        pickedFileName = null;
                        pickedFileDataUri = null;
                      }),
                    ),
                  ],
                  _inputField(p, titleCtrl, 'Project Title'),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    dropdownColor: p.surface,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: _dropdownDeco(p, 'Research Track'),
                    items: const [
                      'Power & Smart Grid',
                      'Renewable Energy',
                      'Industrial Automation',
                      'Embedded & IoT',
                      'Electrical Machines',
                    ]
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() => category = v);
                      }
                    },
                  ),
                  _inputField(p, yearCtrl, 'Academic Year (e.g. 2025/2026)'),
                  _inputField(p, teamCtrl, 'Student Team Members'),
                  _inputField(p, supCtrl, 'Supervisor'),
                  if (pickedFileDataUri == null)
                    _inputField(
                      p,
                      linkCtrl,
                      'Or paste GitHub / Drive Report URL',
                    ),
                  _inputField(p, absCtrl, 'Problem Statement & Abstract'),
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
                  backgroundColor: violet,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: uploading
                    ? null
                    : () async {
                        if (titleCtrl.text.trim().isEmpty ||
                            absCtrl.text.trim().isEmpty) {
                          _showSnack(
                            'Enter a project title and abstract.',
                            isError: true,
                          );
                          return;
                        }
                        setDialogState(() => uploading = true);
                        try {
                          final res = await http.post(
                            Uri.parse('$_baseUrl/api/wave3/projects'),
                            headers: _headers,
                            body: jsonEncode({
                              'title': titleCtrl.text.trim(),
                              'category': category,
                              'academic_year': yearCtrl.text.trim(),
                              'student_names': teamCtrl.text.trim(),
                              'supervisor_name': supCtrl.text.trim(),
                              'uploaded_by_email': widget.userEmail,
                              'abstract': absCtrl.text.trim(),
                              'file_url':
                                  pickedFileDataUri ?? linkCtrl.text.trim(),
                              'status':
                                  _isStaffOrAdmin ? 'Published' : 'Proposed',
                            }),
                          );
                          if (res.statusCode >= 400) {
                            throw Exception('Server returned ${res.statusCode}');
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          _showSnack('Project uploaded to ELEESA Archive!');
                          _loadAllWave3();
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() => uploading = false);
                          }
                          _showSnack(
                            'Project upload failed: $e',
                            isError: true,
                          );
                        }
                      },
                child: Text(
                  uploading ? 'Uploading...' : 'Submit Project',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    } finally {
      titleCtrl.dispose();
      yearCtrl.dispose();
      teamCtrl.dispose();
      supCtrl.dispose();
      linkCtrl.dispose();
      absCtrl.dispose();
    }
  }

  Widget _pickedFileChip({
    required EleesaPalette p,
    required Color color,
    required String fileName,
    required VoidCallback onClear,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: color, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              fileName,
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
            onTap: onClear,
            child: Icon(
              Icons.close_rounded,
              color: p.textSecondary,
              size: 18,
            ),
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
    EleesaPalette p,
    TextEditingController ctrl,
    String hint,
  ) {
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
          EleesaColoredIcon(icon, color: color, size: 48, iconSize: 24),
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