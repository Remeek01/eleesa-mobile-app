import 'package:flutter/material.dart';
import '../../theme/theme_controller.dart';
import '../profile/profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  final String email;
  final String fullName;
  final String roleKey;
  final VoidCallback onLogout;

  const SettingsScreen({
    super.key,
    required this.email,
    required this.fullName,
    required this.roleKey,
    required this.onLogout,
  });

  bool get _isStudent => roleKey == 'student' || roleKey == 'executive';

  @override
  Widget build(BuildContext context) {
    const sizes =  [
      {'label': 'Compact', 'scale': 0.90},
      {'label': 'Standard', 'scale': 1.00},
      {'label': 'Large', 'scale': 1.12},
      {'label': 'Extra Large', 'scale': 1.24},
    ];

    const fonts =  [
      {'label': 'Modern Sans', 'key': 'sans'},
      {'label': 'Technical Mono', 'key': 'mono'},
      {'label': 'Academic Serif', 'key': 'serif'},
      {'label': 'Clean Display', 'key': 'display'},
    ];

    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        final p = eleesaTheme.paletteForRole(roleKey);
        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textPrimary,
            title: const Text('Settings & Appearance'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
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
                        onChanged: eleesaTheme.setPublicInDirectory,
                        title: Text(
                          'Appear in "Know Your People"',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          'Allow verified ELEESA students to see your name, level & photo',
                          style: TextStyle(color: p.textSecondary, fontSize: 12.5),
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
                        style: TextStyle(color: p.textSecondary, fontSize: 12.5),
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
                        style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _headerLabel(p, 'ACCOUNT & SECURITY VAULT'),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.account_circle_outlined, color: p.accent),
                      title: Text(
                        'Profile Photo & Encrypted Vault',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '$email \u2022 AES-256-GCM Protected',
                        style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                      ),
                      trailing: Icon(Icons.chevron_right, color: p.textSecondary),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProfileScreen(
                              email: email,
                              fullName: fullName,
                              roleKey: roleKey,
                            ),
                          ),
                        );
                      },
                    ),
                    Divider(height: 1, color: p.border),
                    ListTile(
                      leading: const Icon(Icons.logout, color: Color(0xFFEF4444)),
                      title: const Text(
                        'Sign Out of ELEESA Grid',
                        style: TextStyle(
                          color: Color(0xFFEF4444),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onTap: onLogout,
                    ),
                  ],
                ),
              ),
            ],
          ),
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