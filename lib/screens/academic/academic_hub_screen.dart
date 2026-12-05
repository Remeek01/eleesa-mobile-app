import 'package:flutter/material.dart';
import '../../services/academic_service.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/content_owner_actions.dart';
import '../../widgets/weekly_schedule_grid.dart';
import 'grid_3d_lab_screen.dart';

typedef JsonMap = Map<String, dynamic>;
typedef JsonMapList = List<JsonMap>;

class AcademicHubScreen extends StatefulWidget {
  final String email;
  final String fullName;
  final String roleKey;
  final String userLevel;
  final int initialTab;
  final bool embedded;

  const AcademicHubScreen({
    super.key,
    required this.email,
    required this.fullName,
    required this.roleKey,
    this.userLevel = '100',
    this.initialTab = 0,
    this.embedded = false,
  });

  @override
  State<AcademicHubScreen> createState() => _AcademicHubScreenState();
}

class _AcademicHubScreenState extends State<AcademicHubScreen> {
  final _service = AcademicService();
  late int _sectionTab; // 0 = Courses, 1 = Timetable, 2 = Calendar
  late String _selectedLevel;
  String _selectedSemester = 'ALL';
  String _timetableType = 'lecture'; // 'lecture' or 'exam'
  bool _gridMode = true;
  bool _loading = true;

  JsonMapList _courses = [];
  JsonMapList _timetables = [];
  JsonMapList _calendar = [];

  bool get _isHod {
    final r = widget.roleKey.toLowerCase().trim();
    return r == 'hod_admin' || r == 'hodadmin' || r == 'hod';
  }

  bool get _isStaff => widget.roleKey.toLowerCase().trim() == 'lecturer' || _isHod;

  bool _canModifyRecord(JsonMap item, {List<String> ownerKeys = const ['lecturer_email', 'uploaded_by_email', 'created_by_email', 'requester_email']}) {
    if (_isHod) return true;
    final me = widget.email.toLowerCase().trim();
    if (me.isEmpty) return false;
    for (final k in ownerKeys) {
      final owner = (item[k] ?? '').toString().toLowerCase().trim();
      if (owner.isNotEmpty) return owner == me;
    }
    final authorName = (item['lecturer_or_invigilator'] ?? item['lecturer_name'] ?? '').toString().toLowerCase().trim();
    return authorName.isNotEmpty && authorName == widget.fullName.toLowerCase().trim();
  }

  @override
  void initState() {
    super.initState();
    _sectionTab = widget.initialTab;
    _selectedLevel = ['100', '200', '300', '400'].contains(widget.userLevel)
        ? widget.userLevel
        : '100';
    _loadAll();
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

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _service.fetchCourses(),
        _service.fetchTimetableAndCalendar(),
      ]);
      if (!mounted) return;
      final courses = _parseMapList(results[0]);
      final rawTt = results[1];
      final ttData = rawTt is Map ? JsonMap.from(rawTt) : <String, dynamic>{};
      setState(() {
        _courses = courses;
        _timetables = _parseMapList(ttData['timetables']);
        _calendar = _parseMapList(ttData['calendar']);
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

  List<DateTime> _currentWeekDates() {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return List.generate(5, (i) => monday.add(Duration(days: i)));
  }

  int _dayToIndex(String rawDay) {
    final d = rawDay.toLowerCase().trim();
    if (d.startsWith('tue') || d == '2') return 2;
    if (d.startsWith('wed') || d == '3') return 3;
    if (d.startsWith('thu') || d == '4') return 4;
    if (d.startsWith('fri') || d == '5') return 5;
    final parsed = DateTime.tryParse(d);
    if (parsed != null && parsed.weekday >= 1 && parsed.weekday <= 5) {
      return parsed.weekday;
    }
    return 1;
  }

  (double, double) _parseTimeRange(String rawSlot) {
    // Supports "07:00-09:00", "13:30–15:30", or "10:00 AM – 12:00 PM"
    final matches = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false)
        .allMatches(rawSlot)
        .toList();
    if (matches.length >= 2) {
      double toHours(RegExpMatch m) {
        int h = int.parse(m.group(1)!);
        final min = int.parse(m.group(2)!);
        final ampm = (m.group(3) ?? '').toUpperCase();
        if (ampm == 'PM' && h < 12) h += 12;
        if (ampm == 'AM' && h == 12) h = 0;
        return h + (min / 60.0);
      }

      final s = toHours(matches[0]).clamp(7.0, 16.5);
      final e = toHours(matches[1]).clamp(s + 0.5, 17.0);
      return (s, e);
    }
    return (9.0, 11.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(widget.roleKey);
        final body = Column(
          children: [
            Container(
              color: p.surface,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      _topSegButton(p, 0, 'Courses & Syllabi'),
                      const SizedBox(width: 8),
                      _topSegButton(p, 1, 'Timetables'),
                      const SizedBox(width: 8),
                      _topSegButton(p, 2, 'Calendar'),
                    ],
                  ),
                  if (_sectionTab != 2) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: ['100', '200', '300', '400'].map((lvl) {
                        final active = _selectedLevel == lvl;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedLevel = lvl),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: active
                                      ? p.accent.withValues(alpha: 0.18)
                                      : p.canvas,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: active ? p.accent : p.border,
                                  ),
                                ),
                                child: Text(
                                  'Lvl $lvl',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: active ? p.accent : p.textSecondary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            Divider(height: 1, color: p.border),
            Expanded(
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: p.accent))
                  : _sectionTab == 0
                      ? RefreshIndicator(
                          onRefresh: _loadAll,
                          child: _buildCoursesView(p),
                        )
                      : (_sectionTab == 1
                          ? _buildTimetableView(p)
                          : _buildCalendarView(p)),
            ),
          ],
        );

        if (widget.embedded) {
          return Container(color: p.canvas, child: body);
        }

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            title: const Text('Courses, Timetables & Calendar'),
          ),
          body: body,
        );
      },
    );
  }

  Widget _topSegButton(EleesaPalette p, int idx, String label) {
    final active = _sectionTab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _sectionTab = idx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? p.accent : p.canvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: active ? p.accent : p.border),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: active ? const Color(0xFF061018) : p.textSecondary,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _build3dLabCard(EleesaPalette p) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => Grid3dLabScreen(roleKey: widget.roleKey),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.accent.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.view_in_ar_rounded, color: p.accent, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'INTERACTIVE 3D SIMULATION',
                    style: TextStyle(
                      color: p.accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '3D Grid & Machines Lab',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Inspect colored 33/11 kV transformer windings and test thermal load',
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: p.accent, size: 16),
          ],
        ),
      ),
    );
  }

  // --- TAB 0: COURSES & CURRICULUM ---
  Widget _buildCoursesView(EleesaPalette p) {
    final filtered = _courses.where((c) {
      if ((c['level'] ?? '').toString() != _selectedLevel) return false;
      if (_selectedSemester != 'ALL' &&
          (c['semester'] ?? '').toString() != _selectedSemester) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _build3dLabCard(p),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: ['ALL', '1', '2'].map((sem) {
                final active = _selectedSemester == sem;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(sem == 'ALL' ? 'All Semesters' : 'Sem $sem'),
                    selected: active,
                    selectedColor: p.accent.withValues(alpha: 0.2),
                    backgroundColor: p.surface,
                    side: BorderSide(color: active ? p.accent : p.border),
                    labelStyle: TextStyle(
                      color: active ? p.accent : p.textSecondary,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                    onSelected: (_) => setState(() => _selectedSemester = sem),
                  ),
                );
              }).toList(),
            ),
            if (_isStaff)
              FilledButton.icon(
                onPressed: () => _openCourseEditor(p),
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: const Color(0xFF061018),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                icon: const Icon(Icons.add, size: 16),
                label: const Text(
                  'Course',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _emptyCard(p, 'No courses published for Level $_selectedLevel yet.')
        else
          ...filtered.map((c) {
            final canModify = _canModifyRecord(c);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: ExpansionTile(
                iconColor: p.accent,
                collapsedIconColor: p.textSecondary,
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        (c['course_code'] ?? '').toString(),
                        style: TextStyle(
                          color: p.accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (c['course_title'] ?? '').toString(),
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Sem ${c['semester']} \u2022 ${c['credit_hours']} Credits \u2022 ${c['lecturer_name']}',
                    style: TextStyle(color: p.textSecondary, fontSize: 12),
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  Divider(color: p.border),
                  _infoLine(
                    p,
                    'Prerequisites',
                    (c['prerequisites'] ?? 'None').toString(),
                  ),
                  _infoLine(
                    p,
                    'Assigned Lecturer',
                    '${c['lecturer_name']} (${c['lecturer_email'] ?? ''})',
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'COURSE OUTLINE & SYLLABUS',
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (c['syllabus'] ?? '').toString(),
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  if (canModify) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () => _openCourseEditor(p, existing: c),
                          icon: Icon(Icons.edit_outlined,
                              size: 16, color: p.accent),
                          label: Text(
                            'Edit',
                            style: TextStyle(
                              color: p.accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        TextButton.icon(
                          onPressed: () async {
                            try {
                              await _service.deleteCourse(
                                id: int.parse(c['id'].toString()),
                                requesterEmail: widget.email,
                              );
                              await _loadAll();
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString())),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.delete_outline,
                              size: 16, color: Colors.redAccent),
                          label: const Text(
                            'Delete',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                            ),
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

  // --- TAB 1: LECTURE & EXAM TIMETABLES (DARK WEEKLY GRID + EDIT/DELETE) ---
  Widget _buildTimetableView(EleesaPalette p) {
    final slots = _timetables.where((t) {
      return (t['level'] ?? '').toString() == _selectedLevel &&
          (t['entry_type'] ?? 'lecture').toString() == _timetableType;
    }).toList();

    final gridItems = slots.map((s) {
      final (startHr, endHr) = _parseTimeRange((s['time_slot'] ?? '').toString());
      return ScheduleBlockItem(
        id: (s['id'] ?? '').toString(),
        code: (s['course_code'] ?? '').toString(),
        title: (s['course_title'] ?? '').toString(),
        venue: (s['venue'] ?? '').toString(),
        groupTag: (s['group_tag'] ?? 'A + B').toString(),
        dayIndex: _dayToIndex((s['day_or_date'] ?? 'Monday').toString()),
        startHour: startHr,
        endHour: endHr,
        isDashed: s['is_dashed'] == true ||
            (s['group_tag'] ?? '').toString().toLowerCase().contains('only'),
        canModify: _canModifyRecord(s),
      );
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              _subPill(p, 'lecture', 'Lecture'),
              const SizedBox(width: 6),
              _subPill(p, 'exam', 'Exam'),
              const Spacer(),
              IconButton(
                tooltip: _gridMode ? 'Switch to List View' : 'Switch to Grid View',
                icon: Icon(
                  _gridMode ? Icons.view_list_rounded : Icons.calendar_view_week_rounded,
                  color: p.accent,
                ),
                onPressed: () => setState(() => _gridMode = !_gridMode),
              ),
              if (_isStaff)
                FilledButton.icon(
                  onPressed: () => _openTimetableEditor(p),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF061018),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'Slot',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _gridMode && _timetableType == 'lecture'
              ? WeeklyScheduleGrid(
                  items: gridItems,
                  weekDates: _currentWeekDates(),
                  onTapItem: (block) {
                    final raw = slots.firstWhere(
                      (e) => e['id'].toString() == block.id,
                      orElse: () => <String, dynamic>{},
                    );
                    if (raw.isNotEmpty) {
                      _showSlotDetailActions(p, raw, block.canModify);
                    }
                  },
                )
              : RefreshIndicator(
                  onRefresh: _loadAll,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    children: [
                      if (slots.isEmpty)
                        _emptyCard(
                          p,
                          'No ${_timetableType == 'exam' ? 'exam' : 'lecture'} entries published for Level $_selectedLevel yet.',
                        )
                      else
                        ...slots.map((s) {
                          final canModify = _canModifyRecord(s);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: p.accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        (s['day_or_date'] ?? '').toString(),
                                        style: TextStyle(
                                          color: p.accent,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        (s['course_code'] ?? '').toString(),
                                        style: TextStyle(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (s['course_title'] ?? '').toString(),
                                        style: TextStyle(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${s['time_slot']} \u2022 ${s['venue']}',
                                        style: TextStyle(
                                          color: p.accent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${_timetableType == 'exam' ? 'Invigilator' : 'Lecturer'}: ${s['lecturer_or_invigilator']}',
                                        style: TextStyle(
                                            color: p.textSecondary,
                                            fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                ContentOwnerActions(
                                  canManage: canModify,
                                  iconColor: p.textSecondary,
                                  itemLabel: 'timetable slot',
                                  onEdit: () =>
                                      _openTimetableEditor(p, existing: s),
                                  onDelete: () async {
                                    await _service.deleteTimetableSlot(
                                      id: int.parse(s['id'].toString()),
                                      requesterEmail: widget.email,
                                    );
                                    await _loadAll();
                                  },
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  void _showSlotDetailActions(
    EleesaPalette p,
    JsonMap slot,
    bool canModify,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${slot['course_code']} \u2014 ${slot['course_title']}',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${slot['day_or_date']} \u2022 ${slot['time_slot']} \u2022 ${slot['venue']}',
              style: TextStyle(color: p.accent, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Lecturer: ${slot['lecturer_or_invigilator'] ?? 'Department Staff'}',
              style: TextStyle(color: p.textSecondary, fontSize: 12.5),
            ),
            if (canModify) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openTimetableEditor(p, existing: slot);
                      },
                      icon: Icon(Icons.edit_outlined, color: p.accent),
                      label: Text('Edit Slot', style: TextStyle(color: p.accent)),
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
                        await _service.deleteTimetableSlot(
                          id: int.parse(slot['id'].toString()),
                          requesterEmail: widget.email,
                        );
                        await _loadAll();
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
    );
  }

  Widget _subPill(EleesaPalette p, String key, String label) {
    final active = _timetableType == key;
    return GestureDetector(
      onTap: () => setState(() => _timetableType = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? p.accent.withValues(alpha: 0.2) : p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? p.accent : p.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? p.accent : p.textSecondary,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  // --- TAB 2: HoD-EDITABLE ACADEMIC CALENDAR (DARK WEEKLY GRID + LIST) ---
  Widget _buildCalendarView(EleesaPalette p) {
    final calGridItems = _calendar.map((ev) {
      final (startHr, endHr) =
          _parseTimeRange((ev['time_slot'] ?? '09:00-11:00').toString());
      return ScheduleBlockItem(
        id: (ev['id'] ?? '').toString(),
        code: (ev['category'] ?? 'ACADEMIC').toString().toUpperCase(),
        title: (ev['title'] ?? '').toString(),
        venue: (ev['event_date'] ?? 'Main Campus').toString(),
        groupTag: (ev['target_level'] ?? 'ALL').toString(),
        dayIndex: _dayToIndex(
          (ev['day_of_week'] ?? ev['event_date'] ?? 'Monday').toString(),
        ),
        startHour: startHr,
        endHour: endHr,
        isDashed: ev['is_dashed'] == true,
        canModify: _isHod,
      );
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _isHod
                      ? 'ACADEMIC CALENDAR (HoD EDIT MODE)'
                      : 'SEMESTER ACADEMIC CALENDAR',
                  style: TextStyle(
                    color: p.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              IconButton(
                tooltip: _gridMode ? 'Milestone List' : 'Weekly Grid',
                icon: Icon(
                  _gridMode
                      ? Icons.view_list_rounded
                      : Icons.calendar_view_week_rounded,
                  color: p.accent,
                ),
                onPressed: () => setState(() => _gridMode = !_gridMode),
              ),
              if (_isHod)
                FilledButton.icon(
                  onPressed: () => _openCalendarEditor(p),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF061018),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'Event',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _gridMode
              ? WeeklyScheduleGrid(
                  items: calGridItems,
                  weekDates: _currentWeekDates(),
                  onTapItem: (block) {
                    final raw = _calendar.firstWhere(
                      (e) => e['id'].toString() == block.id,
                      orElse: () => <String, dynamic>{},
                    );
                    if (raw.isNotEmpty) {
                      _showCalendarDetailActions(p, raw);
                    }
                  },
                )
              : RefreshIndicator(
                  onRefresh: _loadAll,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    children: [
                      if (_calendar.isEmpty)
                        _emptyCard(
                            p, 'No academic calendar milestones posted yet.')
                      else
                        ..._calendar.map((ev) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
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
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.accent.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        (ev['category'] ?? 'ACADEMIC')
                                            .toString()
                                            .toUpperCase(),
                                        style: TextStyle(
                                          color: p.accent,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      (ev['event_date'] ?? '').toString(),
                                      style: TextStyle(
                                        color: p.accent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    ContentOwnerActions(
                                      canManage: _isHod,
                                      iconColor: p.textSecondary,
                                      itemLabel: 'calendar event',
                                      onEdit: () =>
                                          _openCalendarEditor(p, existing: ev),
                                      onDelete: () async {
                                        await _service.deleteCalendarEvent(
                                          id: int.parse(ev['id'].toString()),
                                          requesterEmail: widget.email,
                                        );
                                        await _loadAll();
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  (ev['title'] ?? '').toString(),
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  (ev['description'] ?? '').toString(),
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  void _showCalendarDetailActions(EleesaPalette p, JsonMap ev) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (ev['title'] ?? 'Academic Milestone').toString(),
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${ev['category'] ?? 'Academic'} \u2022 ${ev['event_date'] ?? ''} \u2022 ${ev['time_slot'] ?? '09:00-11:00'}',
              style: TextStyle(color: p.accent, fontWeight: FontWeight.w600),
            ),
            if ((ev['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                (ev['description'] ?? '').toString(),
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
            ],
            if (_isHod) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openCalendarEditor(p, existing: ev);
                      },
                      icon: Icon(Icons.edit_outlined, color: p.accent),
                      label: Text('Edit Event',
                          style: TextStyle(color: p.accent)),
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
                        await _service.deleteCalendarEvent(
                          id: int.parse(ev['id'].toString()),
                          requesterEmail: widget.email,
                        );
                        await _loadAll();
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
    );
  }

  Future<void> _openCourseEditor(
    EleesaPalette p, {
    JsonMap? existing,
  }) async {
    final codeCtrl = TextEditingController(
        text: (existing?['course_code'] ?? '').toString());
    final titleCtrl = TextEditingController(
      text: (existing?['course_title'] ?? '').toString(),
    );
    final creditsCtrl = TextEditingController(
        text: (existing?['credit_hours'] ?? '3').toString());
    final prereqCtrl = TextEditingController(
      text: (existing?['prerequisites'] ?? 'None').toString(),
    );
    final syllabusCtrl =
        TextEditingController(text: (existing?['syllabus'] ?? '').toString());
    final lecNameCtrl = TextEditingController(
      text: (existing?['lecturer_name'] ?? widget.fullName).toString(),
    );
    String lvl = (existing?['level'] ?? _selectedLevel).toString();
    String sem = (existing?['semester'] ?? '1').toString();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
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
                  existing == null
                      ? 'PUBLISH COURSE & SYLLABUS'
                      : 'EDIT COURSE & SYLLABUS',
                  style: TextStyle(
                    color: p.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: codeCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Course Code (e.g., EL 351)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(labelText: 'Course Title'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: lvl,
                        dropdownColor: p.surface,
                        items: ['100', '200', '300', '400']
                            .map(
                              (e) => DropdownMenuItem(
                                value: e,
                                child: Text('Level $e'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setModal(() => lvl = v ?? '100'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: sem,
                        dropdownColor: p.surface,
                        items: ['1', '2']
                            .map(
                              (e) => DropdownMenuItem(
                                value: e,
                                child: Text('Semester $e'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setModal(() => sem = v ?? '1'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: creditsCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(labelText: 'Credit Hours'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: prereqCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(labelText: 'Prerequisites'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: lecNameCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration:
                      const InputDecoration(labelText: 'Assigned Lecturer'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: syllabusCtrl,
                  maxLines: 3,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Course Outline / Syllabus',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    try {
                      await _service.saveCourse({
                        if (existing?['id'] != null) 'id': existing!['id'],
                        'requester_email': widget.email,
                        'course_code': codeCtrl.text,
                        'course_title': titleCtrl.text,
                        'level': lvl,
                        'semester': sem,
                        'credit_hours': creditsCtrl.text,
                        'prerequisites': prereqCtrl.text,
                        'lecturer_name': lecNameCtrl.text,
                        'syllabus': syllabusCtrl.text,
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadAll();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString())),
                        );
                      }
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF061018),
                  ),
                  child: const Text(
                    'Save to Curriculum',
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

  Future<void> _openTimetableEditor(
    EleesaPalette p, {
    JsonMap? existing,
  }) async {
    final isEditing = existing != null;
    final dayCtrl = TextEditingController(
      text: (existing?['day_or_date'] ??
              (_timetableType == 'exam' ? 'Dec 12, 2026' : 'Monday'))
          .toString(),
    );
    final timeCtrl = TextEditingController(
      text: (existing?['time_slot'] ?? '09:00-11:00').toString(),
    );
    final codeCtrl = TextEditingController(
      text: (existing?['course_code'] ?? '').toString(),
    );
    final titleCtrl = TextEditingController(
      text: (existing?['course_title'] ?? '').toString(),
    );
    final venueCtrl = TextEditingController(
      text: (existing?['venue'] ?? 'LH 7').toString(),
    );
    String groupTag = (existing?['group_tag'] ?? 'A + B').toString();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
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
                  '${isEditing ? 'EDIT' : 'ADD'} ${_timetableType.toUpperCase()} SLOT (LEVEL $_selectedLevel)',
                  style: TextStyle(
                    color: p.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 10),
                if (_timetableType == 'lecture')
                  DropdownButtonFormField<String>(
                    initialValue: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday']
                            .contains(dayCtrl.text)
                        ? dayCtrl.text
                        : 'Monday',
                    dropdownColor: p.surface,
                    decoration: const InputDecoration(labelText: 'Day of Week'),
                    items: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday']
                        .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                        .toList(),
                    onChanged: (v) => dayCtrl.text = v ?? 'Monday',
                  )
                else
                  TextField(
                    controller: dayCtrl,
                    style: TextStyle(color: p.textPrimary),
                    decoration: const InputDecoration(labelText: 'Exam Date'),
                  ),
                const SizedBox(height: 8),
                TextField(
                  controller: timeCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Time Slot (e.g., 09:00-11:00)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: ['A + B', 'A only', 'B only'].contains(groupTag)
                      ? groupTag
                      : 'A + B',
                  dropdownColor: p.surface,
                  decoration: const InputDecoration(labelText: 'Class Group'),
                  items: ['A + B', 'A only', 'B only']
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) => setModal(() => groupTag = v ?? 'A + B'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: codeCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(labelText: 'Course Code'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(labelText: 'Course Title'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: venueCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(labelText: 'Venue / Lab'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    try {
                      final payload = {
                        'requester_email': widget.email,
                        'entry_type': _timetableType,
                        'level': _selectedLevel,
                        'day_or_date': dayCtrl.text,
                        'time_slot': timeCtrl.text,
                        'group_tag': groupTag,
                        'course_code': codeCtrl.text,
                        'course_title': titleCtrl.text,
                        'venue': venueCtrl.text,
                        'lecturer_or_invigilator': widget.fullName,
                      };
                      if (isEditing) {
                        await _service.updateTimetableSlot(
                          id: int.parse(existing['id'].toString()),
                          payload: payload,
                        );
                      } else {
                        await _service.addTimetableSlot(payload);
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadAll();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString())),
                        );
                      }
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF061018),
                  ),
                  child: Text(
                    isEditing ? 'Save Slot Changes' : 'Publish Timetable Slot',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openCalendarEditor(
    EleesaPalette p, {
    JsonMap? existing,
  }) async {
    final isEditing = existing != null;
    final titleCtrl = TextEditingController(
      text: (existing?['title'] ?? '').toString(),
    );
    final dateCtrl = TextEditingController(
      text: (existing?['event_date'] ?? 'Jan 15, 2027').toString(),
    );
    final timeCtrl = TextEditingController(
      text: (existing?['time_slot'] ?? '09:00-11:00').toString(),
    );
    final descCtrl = TextEditingController(
      text: (existing?['description'] ?? '').toString(),
    );
    String cat = (existing?['category'] ?? 'Academic').toString();
    String dayName = (existing?['day_of_week'] ?? 'Monday').toString();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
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
                  isEditing
                      ? 'EDIT CALENDAR EVENT (HoD)'
                      : 'PUBLISH CALENDAR EVENT (HoD)',
                  style: TextStyle(
                    color: p.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration:
                      const InputDecoration(labelText: 'Event / Milestone Title'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: ['Academic', 'Deadline', 'Exams', 'Holiday']
                                .contains(cat)
                            ? cat
                            : 'Academic',
                        dropdownColor: p.surface,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: ['Academic', 'Deadline', 'Exams', 'Holiday']
                            .map((e) =>
                                DropdownMenuItem(value: e, child: Text(e)))
                            .toList(),
                        onChanged: (v) => setModal(() => cat = v ?? 'Academic'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: [
                          'Monday',
                          'Tuesday',
                          'Wednesday',
                          'Thursday',
                          'Friday'
                        ].contains(dayName)
                            ? dayName
                            : 'Monday',
                        dropdownColor: p.surface,
                        decoration:
                            const InputDecoration(labelText: 'Grid Column'),
                        items: [
                          'Monday',
                          'Tuesday',
                          'Wednesday',
                          'Thursday',
                          'Friday'
                        ]
                            .map((d) =>
                                DropdownMenuItem(value: d, child: Text(d)))
                            .toList(),
                        onChanged: (v) =>
                            setModal(() => dayName = v ?? 'Monday'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: dateCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Date / Venue Label (e.g., Jan 15, 2027 • LH 7)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: timeCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Grid Time Window (e.g., 09:00-11:00)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  style: TextStyle(color: p.textPrimary),
                  decoration: const InputDecoration(labelText: 'Details'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    try {
                      final payload = {
                        'requester_email': widget.email,
                        'title': titleCtrl.text,
                        'category': cat,
                        'day_of_week': dayName,
                        'event_date': dateCtrl.text,
                        'time_slot': timeCtrl.text,
                        'target_level': 'ALL',
                        'description': descCtrl.text,
                      };
                      if (isEditing) {
                        await _service.updateCalendarEvent(
                          id: int.parse(existing['id'].toString()),
                          payload: payload,
                        );
                      } else {
                        await _service.addCalendarEvent(payload);
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadAll();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString())),
                        );
                      }
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF061018),
                  ),
                  child: Text(
                    isEditing ? 'Save Calendar Changes' : 'Publish Calendar Event',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoLine(EleesaPalette p, String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$k: ',
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: TextStyle(color: p.textPrimary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(EleesaPalette p, String msg) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Text(
        msg,
        textAlign: TextAlign.center,
        style: TextStyle(color: p.textSecondary),
      ),
    );
  }
}