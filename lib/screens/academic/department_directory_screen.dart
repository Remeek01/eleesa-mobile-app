import 'package:flutter/material.dart';
import '../../services/academic_service.dart';
import '../../services/profile_service.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/eleesa_avatar.dart';

typedef JsonMap = Map<String, dynamic>;
typedef JsonMapList = List<JsonMap>;

class DepartmentDirectoryScreen extends StatefulWidget {
  final String email;
  final String roleKey;
  final int initialTab;

  const DepartmentDirectoryScreen({
    super.key,
    required this.email,
    required this.roleKey,
    this.initialTab = 0,
  });

  @override
  State<DepartmentDirectoryScreen> createState() =>
      _DepartmentDirectoryScreenState();
}

class _DepartmentDirectoryScreenState extends State<DepartmentDirectoryScreen> {
  final _academicService = AcademicService();
  final _profileService = ProfileService();
  late int _tab;
  bool _loading = true;
  JsonMap _dept = {};
  JsonMapList _programs = [];
  JsonMapList _staff = [];

  bool get _isHod {
    final r = widget.roleKey.toLowerCase();
    return r == 'hod_admin' || r == 'hodadmin' || r == 'hod';
  }

  bool get _isStaff => widget.roleKey.toLowerCase() == 'lecturer' || _isHod;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _loadData();
  }

  JsonMapList _parseMapList(dynamic source) {
    final result = <JsonMap>[];
    if (source is Iterable) {
      for (final item in source) {
        if (item is Map) {
          result.add(JsonMap.from(item));
        }
      }
    }
    return result;
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _academicService.fetchOverview(email: widget.email, level: '100'),
        _profileService.fetchVisitorHub(),
      ]);
      if (!mounted) return;
      final ov = results[0];
      final pub = results[1];
      final rawAbout = pub['about'];
      final aboutFallback =
          rawAbout is Map ? JsonMap.from(rawAbout) : <String, dynamic>{};
      final rawDept = ov['department'];

      setState(() {
        _dept = rawDept is Map &&
                (rawDept['department_name'] ?? '').toString().isNotEmpty
            ? JsonMap.from(rawDept)
            : aboutFallback;
        _programs = _parseMapList(aboutFallback['programs']);
        _staff = _parseMapList(pub['staff']);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(widget.roleKey);
        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            title: Text(
              _tab == 0
                  ? 'About the Department'
                  : 'Faculty & Staff Directory',
            ),
            actions: [
              if (_tab == 0 && _isHod)
                IconButton(
                  tooltip: 'Edit Department Info',
                  icon: Icon(Icons.edit_note, color: p.accent),
                  onPressed: () => _openDeptEditor(p),
                ),
            ],
          ),
          body: Column(
            children: [
              Container(
                color: p.surface,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    _segBtn(p, 0, 'About Department'),
                    const SizedBox(width: 8),
                    _segBtn(p, 1, 'Staff Directory (${_staff.length})'),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              Expanded(
                child: _loading
                    ? Center(child: CircularProgressIndicator(color: p.accent))
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: _tab == 0 ? _buildAbout(p) : _buildStaff(p),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _segBtn(EleesaPalette p, int idx, String label) {
    final active = _tab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = idx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? p.accent.withValues(alpha: 0.18) : p.canvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: active ? p.accent : p.border),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: active ? p.accent : p.textSecondary,
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAbout(EleesaPalette p) {
    final programsText = _programs.map((pr) {
      final rawTracks = pr['tracks'];
      final tracksStr = rawTracks is Iterable
          ? rawTracks.map((t) => t.toString()).join(', ')
          : '';
      return '\u2022 ${pr['title'] ?? ''} ($tracksStr)';
    }).join('\n\n');

    final presMsg = (_dept['president_message'] ?? '').toString().trim();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_isHod)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton.icon(
              onPressed: () => _openDeptEditor(p),
              icon: const Icon(Icons.edit_document, size: 18),
              label: const Text(
                'HoD: Edit Department Profile & Visitor Portal',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: const Color(0xFF061018),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        _card(
          p,
          'DEPARTMENT OVERVIEW',
          (_dept['department_name'] ??
                  'Department of Electrical & Electronic Engineering')
              .toString(),
          '${_dept['institution'] ?? ''}\n${(_dept['association_name'] ?? _dept['association'] ?? '').toString()}\n\n${_dept['history'] ?? ''}',
        ),
        const SizedBox(height: 12),
        _card(
          p,
          'HEAD OF DEPARTMENT MESSAGE',
          'From the Office of the HoD',
          (_dept['hod_message'] ?? '').toString(),
        ),
        if (presMsg.isNotEmpty) ...[
          const SizedBox(height: 12),
          _card(
            p,
            'ELEESA PRESIDENT MESSAGE',
            'Student Leadership Address',
            presMsg,
          ),
        ],
        const SizedBox(height: 12),
        _card(
          p,
          'VISION & MISSION',
          'Academic & Research Mandate',
          'VISION:\n${_dept['vision'] ?? ''}\n\nMISSION:\n${_dept['mission'] ?? ''}',
        ),
        const SizedBox(height: 12),
        _card(
          p,
          'PROGRAMS OFFERED',
          'Undergraduate & Postgraduate Tracks',
          programsText,
        ),
        const SizedBox(height: 12),
        _card(
          p,
          'CONTACT, LOCATION & OFFICE HOURS',
          (_dept['location'] ?? '').toString(),
          'Hours: ${_dept['office_hours'] ?? ''}\nEmail: ${_dept['contact_email'] ?? 'eee.dept@umat.edu.gh'}\nPhone: ${_dept['contact_phone'] ?? '+233 (0) 312 320 324'}',
        ),
      ],
    );
  }

  Widget _buildStaff(EleesaPalette p) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_isStaff)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              onPressed: () => _openMyStaffEditor(p),
              icon: Icon(Icons.edit_outlined, color: p.accent),
              label: Text(
                'Update My Courses Taught, Research & Consultation Hours',
                style: TextStyle(
                  color: p.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: p.accent),
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              ),
            ),
          ),
        if (_staff.isEmpty)
          _card(
            p,
            'FACULTY REGISTRY',
            'No Staff Profiles Yet',
            'Lecturers and HoD appear here once their faculty profile is completed.',
          )
        else
          ..._staff.map((s) {
            final roleStr = (s['role'] ?? '').toString().toLowerCase();
            final isHod = roleStr == 'hod_admin' ||
                roleStr == 'hodadmin' ||
                roleStr == 'hod';
            final color =
                isHod ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
            final name = (s['full_name'] ?? 'Faculty').toString();
            final avatarData = (s['avatar_data'] ?? '').toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      EleesaAvatar(
                        name: name,
                        avatarData: avatarData,
                        radius: 23,
                        accentColor: color,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (s['academic_title'] ?? 'LECTURER')
                                  .toString()
                                  .toUpperCase(),
                              style: TextStyle(
                                color: color,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              name,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              (s['email'] ?? '').toString(),
                              style: TextStyle(color: p.accent, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 18, color: p.border),
                  _staffRow(
                    p,
                    'Office Location',
                    (s['office_location'] ?? 'Engineering Block').toString(),
                  ),
                  _staffRow(
                    p,
                    'Courses Taught',
                    (s['courses_taught'] ?? s['specialization'] ?? '')
                        .toString(),
                  ),
                  _staffRow(
                    p,
                    'Research Interests',
                    (s['research_interests'] ?? s['specialization'] ?? '')
                        .toString(),
                  ),
                  _staffRow(
                    p,
                    'Consultation Hours',
                    (s['office_hours'] ?? 'By Appointment').toString(),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _staffRow(EleesaPalette p, String label, String val) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              val,
              style: TextStyle(color: p.textPrimary, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(EleesaPalette p, String kicker, String title, String body) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            kicker,
            style: TextStyle(
              color: p.accent,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _editorField(
    EleesaPalette p,
    TextEditingController ctrl,
    String label, {
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        maxLines: maxLines,
        keyboardType: keyboardType,
        style: TextStyle(color: p.textPrimary, fontSize: 13.5),
        decoration: InputDecoration(
          labelText: label,
          alignLabelWithHint: maxLines > 1,
          labelStyle: TextStyle(color: p.textSecondary, fontSize: 12.5),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: p.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: p.accent, width: 1.4),
          ),
        ),
      ),
    );
  }

  Future<void> _openDeptEditor(EleesaPalette p) async {
    final nameCtrl = TextEditingController(
      text: (_dept['department_name'] ??
              'Department of Electrical & Electronic Engineering')
          .toString(),
    );
    final instCtrl = TextEditingController(
      text: (_dept['institution'] ??
              'University of Mines and Technology (UMaT)')
          .toString(),
    );
    final assocCtrl = TextEditingController(
      text: (_dept['association_name'] ??
              _dept['association'] ??
              'Electrical & Electronic Engineering Students Association (ELEESA)')
          .toString(),
    );
    final histCtrl = TextEditingController(
      text: (_dept['history'] ?? '').toString(),
    );
    final hodCtrl = TextEditingController(
      text: (_dept['hod_message'] ?? '').toString(),
    );
    final presCtrl = TextEditingController(
      text: (_dept['president_message'] ?? '').toString(),
    );
    final visCtrl = TextEditingController(
      text: (_dept['vision'] ?? '').toString(),
    );
    final misCtrl = TextEditingController(
      text: (_dept['mission'] ?? '').toString(),
    );
    final locCtrl = TextEditingController(
      text: (_dept['location'] ?? '').toString(),
    );
    final hrsCtrl = TextEditingController(
      text: (_dept['office_hours'] ?? '').toString(),
    );
    final emailCtrl = TextEditingController(
      text: (_dept['contact_email'] ?? 'eee.dept@umat.edu.gh').toString(),
    );
    final phoneCtrl = TextEditingController(
      text: (_dept['contact_phone'] ?? '+233 (0) 312 320 324').toString(),
    );
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => FractionallySizedBox(
          heightFactor: 0.9,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'HOD: EDIT FULL DEPARTMENT & VISITOR PORTAL',
                  style: TextStyle(
                    color: p.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _editorField(p, nameCtrl, 'Department Name'),
                        _editorField(p, instCtrl, 'Institution'),
                        _editorField(p, assocCtrl, 'Student Association Name'),
                        _editorField(
                          p,
                          histCtrl,
                          'Department History & Overview',
                          maxLines: 3,
                        ),
                        _editorField(
                          p,
                          hodCtrl,
                          'HoD Welcome Message',
                          maxLines: 3,
                        ),
                        _editorField(
                          p,
                          presCtrl,
                          'ELEESA President Message (Optional)',
                          maxLines: 2,
                        ),
                        _editorField(
                          p,
                          visCtrl,
                          'Vision Statement',
                          maxLines: 2,
                        ),
                        _editorField(
                          p,
                          misCtrl,
                          'Mission Statement',
                          maxLines: 2,
                        ),
                        _editorField(p, locCtrl, 'Campus Location'),
                        _editorField(p, hrsCtrl, 'Office Hours'),
                        _editorField(
                          p,
                          emailCtrl,
                          'Department Contact Email',
                          keyboardType: TextInputType.emailAddress,
                        ),
                        _editorField(
                          p,
                          phoneCtrl,
                          'Department Contact Phone',
                          keyboardType: TextInputType.phone,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          setSheetState(() => saving = true);
                          try {
                            await _academicService.updateDepartmentInfo({
                              'requester_email': widget.email,
                              'department_name': nameCtrl.text.trim(),
                              'institution': instCtrl.text.trim(),
                              'association_name': assocCtrl.text.trim(),
                              'history': histCtrl.text.trim(),
                              'hod_message': hodCtrl.text.trim(),
                              'president_message': presCtrl.text.trim(),
                              'vision': visCtrl.text.trim(),
                              'mission': misCtrl.text.trim(),
                              'location': locCtrl.text.trim(),
                              'office_hours': hrsCtrl.text.trim(),
                              'contact_email': emailCtrl.text.trim(),
                              'contact_phone': phoneCtrl.text.trim(),
                            });
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _loadData();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Department info synced across Student, Lecturer, HoD & Visitor portals!',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            setSheetState(() => saving = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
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
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF061018),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF061018),
                          ),
                        )
                      : const Text(
                          'Publish Changes to Grid & Visitor Portal',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMyStaffEditor(EleesaPalette p) async {
    final me = _staff.firstWhere(
      (s) =>
          (s['email'] ?? '').toString().toLowerCase() ==
          widget.email.toLowerCase(),
      orElse: () => {},
    );
    final locCtrl = TextEditingController(
      text: (me['office_location'] ?? 'Engineering Block').toString(),
    );
    final hrsCtrl = TextEditingController(
      text: (me['office_hours'] ?? 'Wed 2:00 PM - 4:00 PM').toString(),
    );
    final coursesCtrl = TextEditingController(
      text: (me['courses_taught'] ?? '').toString(),
    );
    final resCtrl = TextEditingController(
      text: (me['research_interests'] ?? '').toString(),
    );
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'UPDATE FACULTY DIRECTORY CARD',
                  style: TextStyle(
                    color: p.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration:
                      const InputDecoration(labelText: 'Office Location'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hrsCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration:
                      const InputDecoration(labelText: 'Consultation Hours'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: coursesCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Courses Taught (e.g., EL 351, EL 454)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: resCtrl,
                  maxLines: 2,
                  style: TextStyle(color: p.textPrimary),
                  decoration:
                      const InputDecoration(labelText: 'Research Interests'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          setSheetState(() => saving = true);
                          try {
                            await _academicService.updateStaffProfile({
                              'requester_email': widget.email,
                              'office_location': locCtrl.text,
                              'office_hours': hrsCtrl.text,
                              'courses_taught': coursesCtrl.text,
                              'research_interests': resCtrl.text,
                            });
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _loadData();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Faculty directory card updated!',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            setSheetState(() => saving = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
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
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF061018),
                  ),
                  child: saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF061018),
                          ),
                        )
                      : const Text(
                          'Save Faculty Card',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}