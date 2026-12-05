import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../theme/theme_controller.dart';
import '../../widgets/content_owner_actions.dart';

typedef W5Map = Map<String, dynamic>;

class Wave5ToolsHub extends StatefulWidget {
  final int initialTabIndex;
  final String userRole;
  final String userName;
  final String userLevel;
  final Color accentColor;

  const Wave5ToolsHub({
    super.key,
    this.initialTabIndex = 0,
    this.userRole = 'student',
    this.userName = 'Maxwell Amoah',
    this.userLevel = '300',
    this.accentColor = const Color(0xFF00E5FF),
  });

  @override
  State<Wave5ToolsHub> createState() => _Wave5ToolsHubState();
}

class _Wave5CourseRow {
  final TextEditingController codeCtrl;
  final TextEditingController creditsCtrl;
  final TextEditingController markCtrl;

  _Wave5CourseRow({
    required String code,
    required String credits,
    required String mark,
  })  : codeCtrl = TextEditingController(text: code),
        creditsCtrl = TextEditingController(text: credits),
        markCtrl = TextEditingController(text: mark);

  void dispose() {
    codeCtrl.dispose();
    creditsCtrl.dispose();
    markCtrl.dispose();
  }
}

class _Wave5ToolsHubState extends State<Wave5ToolsHub>
    with SingleTickerProviderStateMixin {
  static const String _baseUrl = 'https://eleesa-backend.onrender.com';

  late TabController _tabController;
  final List<_Wave5CourseRow> _courses = [
    _Wave5CourseRow(code: 'EL 351', credits: '3', mark: '78'),
    _Wave5CourseRow(code: 'EL 353', credits: '3', mark: '71'),
    _Wave5CourseRow(code: 'EL 356', credits: '2', mark: '84'),
  ];

  final _voltageCtrl = TextEditingController(text: '415');
  final _currentCtrl = TextEditingController(text: '18.5');
  final _pfCtrl = TextEditingController(text: '0.85');

  List<W5Map> _tickets = [];
  bool _loadingTickets = true;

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
    _loadTickets();
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (final c in _courses) {
      c.dispose();
    }
    _voltageCtrl.dispose();
    _currentCtrl.dispose();
    _pfCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    setState(() => _loadingTickets = true);
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/wave5/feedback'));
      final data = jsonDecode(res.body) as W5Map;
      if (!mounted) return;
      setState(() {
        _tickets = List<W5Map>.from(data['tickets'] ?? []);
        _loadingTickets = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingTickets = false);
    }
  }

  void _snack(String msg, EleesaPalette p, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? const Color(0xFFDC2626)
            : (p.isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  (String, Color) _umatHonoursClass(double cwa, bool isDark) {
    if (cwa >= 70.0) {
      return (
        'First Class',
        isDark ? const Color(0xFF34D399) : const Color(0xFF059669)
      );
    } else if (cwa >= 60.0) {
      return (
        'Second Class Upper',
        isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7)
      );
    } else if (cwa >= 50.0) {
      return (
        'Second Class Lower',
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)
      );
    } else if (cwa >= 40.0) {
      return (
        'Pass',
        isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C)
      );
    }
    return ('Fail', isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626));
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

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            title: Text(
              'EEE Tools, Forms & Help Desk',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              IconButton(
                icon: Icon(Icons.refresh_rounded, color: accent),
                tooltip: 'Refresh Help Desk',
                onPressed: _loadTickets,
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: accent,
              indicatorWeight: 3,
              labelColor: accent,
              unselectedLabelColor: p.textSecondary,
              labelStyle:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              tabs: const [
                Tab(
                    icon: Icon(Icons.calculate_rounded, size: 19),
                    text: 'CWA & Power'),
                Tab(
                    icon: Icon(Icons.description_rounded, size: 19),
                    text: 'Forms'),
                Tab(
                    icon: Icon(Icons.support_agent_rounded, size: 19),
                    text: 'Help Desk'),
              ],
            ),
          ),
          floatingActionButton: _tabController.index == 2
              ? FloatingActionButton.extended(
                  backgroundColor: violet,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_comment_rounded),
                  label: const Text('New Ticket',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: () => _openTicketDialog(p, violet),
                )
              : null,
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildToolsAndCwaTab(p, accent, emerald, amber),
              _buildFormsTab(p, emerald),
              _buildHelpDeskTab(p, accent, emerald, amber, violet),
            ],
          ),
        );
      },
    );
  }

  Widget _buildToolsAndCwaTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
  ) {
    double totalCredits = 0;
    double weightedMarks = 0;
    for (final row in _courses) {
      final cr = double.tryParse(row.creditsCtrl.text.trim()) ?? 0;
      final mark =
          (double.tryParse(row.markCtrl.text.trim()) ?? 0).clamp(0.0, 100.0);
      if (cr > 0) {
        totalCredits += cr;
        weightedMarks += cr * mark;
      }
    }
    final cwa = totalCredits > 0 ? (weightedMarks / totalCredits) : 0.0;
    final (classStanding, classColor) = _umatHonoursClass(cwa, p.isDark);

    final vLine = double.tryParse(_voltageCtrl.text.trim()) ?? 0;
    final iLine = double.tryParse(_currentCtrl.text.trim()) ?? 0;
    final pfClamped =
        (double.tryParse(_pfCtrl.text.trim()) ?? 0.85).clamp(0.0, 1.0);
    final apparentS = math.sqrt(3) * vLine * iLine;
    final activeP = apparentS * pfClamped;
    final reactiveQ =
        apparentS * math.sqrt((1.0 - pfClamped * pfClamped).clamp(0.0, 1.0));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        // UMaT CWA Hero Summary Card
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: p.isDark
                  ? [const Color(0xFF0F2942), const Color(0xFF161A22)]
                  : [const Color(0xFFE0F2FE), Colors.white],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              _iconBadge(Icons.school_rounded, accent, size: 48, iconSize: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'UMaT SEMESTER CWA',
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${cwa.toStringAsFixed(2)}%',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _badge(classStanding, classColor),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Credits: ${totalCredits.toStringAsFixed(0)} \u2022 Weighted Sum: ${weightedMarks.toStringAsFixed(1)}',
                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Course Marks Table Card
        _card(
          p: p,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _iconBadge(Icons.calculate_rounded, accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Course Marks & Credit Hours',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Formula: \u03A3(Mark % \u00D7 Credits) \u00F7 \u03A3Credits',
                          style:
                              TextStyle(color: p.textSecondary, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...List.generate(_courses.length, (index) {
                final row = _courses[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: row.codeCtrl,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600),
                          decoration: _deco(p, 'Course Code'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: row.creditsCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600),
                          decoration: _deco(p, 'Credits'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: row.markCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                              color: accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800),
                          decoration: _deco(p, 'Mark %'),
                        ),
                      ),
                      if (_courses.length > 1)
                        IconButton(
                          icon: Icon(Icons.remove_circle_outline_rounded,
                              color: p.textSecondary, size: 20),
                          tooltip: 'Remove Course',
                          onPressed: () {
                            setState(() {
                              final removed = _courses.removeAt(index);
                              removed.dispose();
                            });
                          },
                        ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: accent),
                  foregroundColor: accent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Course Row',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                onPressed: () {
                  setState(() {
                    _courses.add(_Wave5CourseRow(
                        code: 'EL 355', credits: '3', mark: '75'));
                  });
                },
              ),
            ],
          ),
        ),

        // Three-Phase AC Power Calculator Card
        _card(
          p: p,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _iconBadge(Icons.bolt_rounded, amber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Three-Phase AC Power Calculator',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Balanced 3\u03C6 line-to-line power triangle (S = \u221A3 \u00B7 V_L \u00B7 I_L)',
                          style:
                              TextStyle(color: p.textSecondary, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _voltageCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                      decoration: _deco(p, 'V_Line (V)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _currentCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                      decoration: _deco(p, 'I_Line (A)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pfCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                      decoration: _deco(p, 'PF (0-1)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _metricTile(p, 'Active (P)',
                        '${(activeP / 1000).toStringAsFixed(2)} kW', emerald),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricTile(
                        p,
                        'Reactive (Q)',
                        '${(reactiveQ / 1000).toStringAsFixed(2)} kVAR',
                        amber),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricTile(
                        p,
                        'Apparent (S)',
                        '${(apparentS / 1000).toStringAsFixed(2)} kVA',
                        accent),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricTile(EleesaPalette p, String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: p.isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(
            val,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildFormsTab(EleesaPalette p, Color emerald) {
    final forms = [
      (
        'Industrial Attachment Introductory Letter Request',
        'UMaT EEE / Attachment Office \u2022 Required for ECG, GRIDCo, VRA & Mine placements',
        'https://umat.edu.gh/eee/forms/attachment-letter',
        Icons.engineering_rounded,
        const Color(0xFF0284C7),
      ),
      (
        'Laboratory Safety & Equipment Sign-Off Form',
        'Power, Machines, Electronics, Control & Telecom Labs \u2022 Mandatory PPE checklist',
        'https://umat.edu.gh/eee/forms/lab-clearance',
        Icons.health_and_safety_rounded,
        emerald,
      ),
      (
        'Final-Year Capstone Project Proposal Template',
        'Level 400 \u2022 Problem statement, block diagram, methodology & supervisor sign-off',
        'https://umat.edu.gh/eee/forms/project-proposal',
        Icons.architecture_rounded,
        const Color(0xFFD97706),
      ),
      (
        'Course Registration & Add/Drop Slip',
        'Academic Registry / Departmental Advisor \u2022 Semester 1 & 2 verification',
        'https://umat.edu.gh/eee/forms/course-registration',
        Icons.assignment_turned_in_rounded,
        const Color(0xFF7C3AED),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: forms.map((f) {
        final (title, subtitle, url, iconData, badgeColor) = f;
        return _card(
          p: p,
          child: Row(
            children: [
              _iconBadge(iconData, badgeColor, size: 44, iconSize: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.copy_rounded, color: badgeColor, size: 20),
                tooltip: 'Copy Form Link',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: url));
                  _snack('Copied link for $title.', p);
                },
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHelpDeskTab(
    EleesaPalette p,
    Color accent,
    Color emerald,
    Color amber,
    Color violet,
  ) {
    if (_loadingTickets) {
      return Center(child: CircularProgressIndicator(color: accent));
    }
    if (_tickets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _iconBadge(Icons.support_agent_rounded, violet,
                  size: 56, iconSize: 30),
              const SizedBox(height: 12),
              Text(
                'No Help Desk Tickets Yet',
                style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap "New Ticket" below to report a lab issue or reach ELEESA executives.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: _tickets.map((t) {
        final st = '${t['status']}';
        final stColor =
            st == 'Resolved' ? emerald : (st == 'In Review' ? amber : accent);
        return _card(
          p: p,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _badge('${t['category']}', violet),
                  const Spacer(),
                  _badge(st.toUpperCase(), stColor),
                  ContentOwnerActions(
                    canManage: _canManageTicket(t),
                    itemLabel: 'ticket',
                    iconColor: p.textSecondary,
                    onEdit: () => _openEditTicketDialog(p, violet, t),
                    onDelete: () => _deleteTicket(p, t['ticket_id']),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${t['subject']}',
                style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5),
              ),
              const SizedBox(height: 4),
              Text(
                '${t['message']}',
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text(
                'By ${t['submitted_by']} (${t['sender_role']} \u2022 Lvl ${t['sender_level']})',
                style: TextStyle(color: p.textSecondary, fontSize: 11.5),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  void _openTicketDialog(EleesaPalette p, Color violet) {
    final subjCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    String category = 'Help Desk';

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
            _iconBadge(Icons.support_agent_rounded, violet,
                size: 36, iconSize: 20),
            const SizedBox(width: 10),
            Text(
              'Submit Help Desk Ticket',
              style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                dropdownColor: p.surface,
                style: TextStyle(
                    color: p.textPrimary, fontWeight: FontWeight.w600),
                decoration: _deco(p, 'Category'),
                items: [
                  'Help Desk',
                  'Lab & Facility',
                  'Suggestion',
                  'Academic Query'
                ]
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => category = v ?? category,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: subjCtrl,
                style: TextStyle(color: p.textPrimary),
                decoration: _deco(p, 'Subject'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: msgCtrl,
                maxLines: 3,
                style: TextStyle(color: p.textPrimary),
                decoration: _deco(p, 'Describe your request or feedback'),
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
              backgroundColor: violet,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (subjCtrl.text.trim().isEmpty || msgCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx);
              try {
                final res = await http.post(
                  Uri.parse('$_baseUrl/api/wave5/feedback'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    'category': category,
                    'subject': subjCtrl.text.trim(),
                    'message': msgCtrl.text.trim(),
                    'submitted_by': widget.userName,
                    'sender_role': widget.userRole,
                    'sender_level': widget.userLevel,
                  }),
                );
                if (res.statusCode >= 400) {
                  throw Exception('Server returned ${res.statusCode}');
                }
                _snack('Ticket logged to ELEESA Help Desk!', p);
                _loadTickets();
              } catch (e) {
                _snack('Could not submit ticket: $e', p, isError: true);
              }
            },
            child: const Text('Submit Ticket',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  bool _canManageTicket(W5Map t) {
    final role = widget.userRole.toLowerCase().trim();
    if (role == 'hod' ||
        role == 'hod_admin' ||
        role == 'hodadmin' ||
        role == 'admin') {
      return true;
    }
    final myName = widget.userName.trim().toLowerCase();
    final ownerName = '${t['submitted_by'] ?? ''}'.trim().toLowerCase();
    return myName.isNotEmpty && ownerName.isNotEmpty && myName == ownerName;
  }

  Future<void> _deleteTicket(EleesaPalette p, dynamic id) async {
    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/api/wave5/feedback/$id'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_name': widget.userName,
          'user_role': widget.userRole,
        }),
      );
      if (res.statusCode >= 400) {
        final data = jsonDecode(res.body);
        _snack(data['message'] ?? 'Could not delete ticket.', p,
            isError: true);
        return;
      }
      _snack('Ticket deleted.', p);
      _loadTickets();
    } catch (e) {
      _snack('Could not delete ticket: $e', p, isError: true);
    }
  }

  Future<void> _openEditTicketDialog(
      EleesaPalette p, Color violet, W5Map t) async {
    final subjCtrl = TextEditingController(text: '${t['subject'] ?? ''}');
    final msgCtrl = TextEditingController(text: '${t['message'] ?? ''}');
    const categories = [
      'Help Desk',
      'Lab & Facility',
      'Suggestion',
      'Academic Query'
    ];
    String category = categories.contains('${t['category']}')
        ? '${t['category']}'
        : 'Help Desk';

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
            'Edit Help Desk Ticket',
            style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: p.surface,
                  style: TextStyle(
                      color: p.textPrimary, fontWeight: FontWeight.w600),
                  decoration: _deco(p, 'Category'),
                  items: categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => category = v ?? category,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: subjCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _deco(p, 'Subject'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: msgCtrl,
                  maxLines: 3,
                  style: TextStyle(color: p.textPrimary),
                  decoration: _deco(p, 'Message'),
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
                backgroundColor: violet,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final nextSubject = subjCtrl.text.trim();
                final nextMessage = msgCtrl.text.trim();
                if (nextSubject.isEmpty || nextMessage.isEmpty) return;
                Navigator.pop(ctx);
                try {
                  final res = await http.put(
                    Uri.parse('$_baseUrl/api/wave5/feedback/${t['ticket_id']}'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      'category': category,
                      'subject': nextSubject,
                      'message': nextMessage,
                      'user_name': widget.userName,
                      'user_role': widget.userRole,
                    }),
                  );
                  if (res.statusCode >= 400) {
                    final data = jsonDecode(res.body);
                    _snack(data['message'] ?? 'Could not update ticket.', p,
                        isError: true);
                    return;
                  }
                  _snack('Ticket updated.', p);
                  _loadTickets();
                } catch (e) {
                  _snack('Could not update ticket: $e', p, isError: true);
                }
              },
              child: const Text('Save Changes',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    } finally {
      subjCtrl.dispose();
      msgCtrl.dispose();
    }
  }

  InputDecoration _deco(EleesaPalette p, String label) {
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

  Widget _card({required EleesaPalette p, required Widget child}) {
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

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}