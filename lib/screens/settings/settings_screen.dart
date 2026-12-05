import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../theme/theme_controller.dart';

class SettingsScreen extends StatefulWidget {
  final String email;
  final String fullName;
  final String roleKey;
  final VoidCallback onLogout;
  final String authToken;
  final bool embedded;

  const SettingsScreen({
    super.key,
    required this.email,
    required this.fullName,
    required this.roleKey,
    required this.onLogout,
    this.authToken = '',
    this.embedded = false,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String _baseUrl = 'https://eleesa-backend.onrender.com';

  bool _savingVisibility = false;

  bool get _isStudent {
    final r = widget.roleKey.toLowerCase().trim();
    return r == 'student' || r == 'executive';
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (widget.authToken.trim().isNotEmpty)
          'Authorization': 'Bearer ${widget.authToken.trim()}',
      };

  @override
  void initState() {
    super.initState();
    if (_isStudent && widget.email.trim().isNotEmpty) {
      _syncDirectoryVisibilityFromServer();
    }
  }

  Future<void> _syncDirectoryVisibilityFromServer() async {
    try {
      final uri = Uri.parse('$_baseUrl/api/profile/visibility').replace(
        queryParameters: {'email': widget.email.trim()},
      );
      final res = await http.get(uri, headers: _headers);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final remoteValue = data['public_in_directory'];
        if (remoteValue is bool && remoteValue != eleesaTheme.publicInDirectory) {
          eleesaTheme.setPublicInDirectory(remoteValue);
        }
      }
    } catch (_) {
      // Keep local preference silently if offline or endpoint not yet updated.
    }
  }

  Future<void> _handleDirectoryVisibilityChanged(bool value) async {
    if (_savingVisibility) return;
    final previous = eleesaTheme.publicInDirectory;

    eleesaTheme.setPublicInDirectory(value);
    setState(() => _savingVisibility = true);

    try {
      final res = await http.patch(
        Uri.parse('$_baseUrl/api/profile/visibility'),
        headers: _headers,
        body: jsonEncode({
          'email': widget.email.trim(),
          'public_in_directory': value,
        }),
      );
      if (res.statusCode >= 400) {
        throw Exception('Server returned ${res.statusCode}');
      }
    } catch (_) {
      eleesaTheme.setPublicInDirectory(previous);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFDC2626),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            content: const Text(
              'Could not update directory visibility. Check your connection.',
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingVisibility = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const sizes = [
      {'label': 'Compact', 'scale': 0.90},
      {'label': 'Standard', 'scale': 1.00},
      {'label': 'Large', 'scale': 1.12},
      {'label': 'Extra Large', 'scale': 1.24},
    ];

    const fonts = [
      {'label': 'Modern Sans', 'key': 'sans'},
      {'label': 'Technical Mono', 'key': 'mono'},
      {'label': 'Academic Serif', 'key': 'serif'},
      {'label': 'Clean Display', 'key': 'display'},
    ];

    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(widget.roleKey);
        final listContent = ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            _headerLabel(p, 'APPEARANCE & TYPOGRAPHY'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: eleesaTheme.isDark,
                    activeThumbColor: p.accent,
                    onChanged: eleesaTheme.setDarkMode,
                    title: Text(
                      'Obsidian Dark Theme',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      eleesaTheme.isDark
                          ? 'High-contrast obsidian slate mode active'
                          : 'Daylight studio mode active',
                      style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                    ),
                  ),
                  Divider(height: 20, color: p.border),
                  Text(
                    'Font Size',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: sizes.map((item) {
                      final scale = item['scale'] as double;
                      final selected =
                          (eleesaTheme.fontScale - scale).abs() < 0.01;
                      return ChoiceChip(
                        label: Text(item['label'] as String),
                        selected: selected,
                        selectedColor: p.accent.withValues(alpha: 0.22),
                        backgroundColor: p.canvas,
                        side: BorderSide(
                          color: selected ? p.accent : p.border,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? p.accent : p.textSecondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        onSelected: (_) => eleesaTheme.setFontScale(scale),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Font Type',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: fonts.map((item) {
                      final key = item['key']!;
                      final selected = eleesaTheme.fontType == key;
                      return ChoiceChip(
                        label: Text(item['label']!),
                        selected: selected,
                        selectedColor: p.accent.withValues(alpha: 0.22),
                        backgroundColor: p.canvas,
                        side: BorderSide(
                          color: selected ? p.accent : p.border,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? p.accent : p.textSecondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        onSelected: (_) => eleesaTheme.setFontType(key),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.canvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Live Typography Preview',
                          style: TextStyle(
                            color: p.accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'UMaT Electrical & Electronic Engineering — Grid Ready',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _headerLabel(p, 'COMMUNITY & NOTIFICATIONS'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  if (_isStudent) ...[
                    SwitchListTile(
                      value: eleesaTheme.publicInDirectory,
                      activeThumbColor: p.accent,
                      onChanged: _savingVisibility
                          ? null
                          : _handleDirectoryVisibilityChanged,
                      title: Text(
                        'Appear in "Know Your People"',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        'Allow verified ELEESA students to see your name, level & photo',
                        style:
                            TextStyle(color: p.textSecondary, fontSize: 12.5),
                      ),
                    ),
                    Divider(height: 1, color: p.border),
                  ],
                  SwitchListTile(
                    value: eleesaTheme.notifyNotices,
                    activeThumbColor: p.accent,
                    onChanged: eleesaTheme.setNotifyNotices,
                    title: Text(
                      'Department & IEEE/GhIE Notices',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      'Receive alerts for seminars, deadlines & HoD notices',
                      style:
                          TextStyle(color: p.textSecondary, fontSize: 12.5),
                    ),
                  ),
                  Divider(height: 1, color: p.border),
                  SwitchListTile(
                    value: eleesaTheme.notifyTimetable,
                    activeThumbColor: p.accent,
                    onChanged: eleesaTheme.setNotifyTimetable,
                    title: Text(
                      'Lecture & Exam Timetable Alerts',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      'Daily schedule reminders for your assigned courses',
                      style:
                          TextStyle(color: p.textSecondary, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        if (widget.embedded) {
          return ColoredBox(color: p.canvas, child: listContent);
        }

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            title: const Text('Settings & Appearance'),
          ),
          body: listContent,
        );
      },
    );
  }

  Widget _headerLabel(EleesaPalette p, String text) {
    return Text(
      text,
      style: TextStyle(
        color: p.accent,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
      ),
    );
  }
}