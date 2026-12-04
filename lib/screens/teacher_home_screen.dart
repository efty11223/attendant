// lib/screens/teacher_home_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:attendant/services/auth_service.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/screens/cr/enroll_students_screen.dart';
import 'package:attendant/screens/teacher/take_attendance_screen.dart';
import 'package:attendant/screens/teacher/qr_scanner_screen.dart';
import 'package:attendant/screens/teacher/attendance_history_screen.dart';
import 'package:attendant/screens/teacher/student_records_screen.dart';
// 🎯 NEW IMPORT: Import the screen we just created
import 'package:attendant/screens/section_report_screen.dart';
// 🎯 NEW IMPORT: Import Settings Screen
import 'package:attendant/screens/settings_screen.dart';
import 'package:attendant/theme/app_themes.dart';

class TeacherHomeScreen extends StatefulWidget {
  static const routeName = '/teacher-home';

  const TeacherHomeScreen({super.key});

  @override
  State<TeacherHomeScreen> createState() => _TeacherHomeScreenState();
}

class _TeacherHomeScreenState extends State<TeacherHomeScreen> {
  final db = DatabaseHelper.instance;
  List<Section> _sections = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchSections();
  }

  Future<void> _fetchSections() async {
    setState(() {
      _isLoading = true;
    });
    final sectionsData = await db.getSections();
    if (!mounted) return;
    setState(() {
      _sections = sectionsData;
      _isLoading = false;
    });
  }

  Future<void> _openSectionManagement() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            const EnrollStudentsScreen(enableRosterManagement: true),
      ),
    );
    if (mounted) {
      await _fetchSections();
    }
  }

  // 🎯 Function to handle section deletion for teachers (KEPT AS IS)
  Future<void> _deleteSection(Section section) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Confirm Section Deletion',
          style: TextStyle(color: Color.fromARGB(255, 160, 70, 64)),
        ),
        content: Text(
          'WARNING: Are you sure you want to permanently delete section "${section.name} - ${section.semester}"?\n\nThis will delete **ALL** related student enrollments and attendance records for this section.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete Permanently',
              style: TextStyle(color: Color.fromARGB(255, 160, 70, 64)),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && section.id != null) {
      setState(() => _isLoading = true);
      try {
        await db.deleteSection(section.id!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Section "${section.name}" and all associated data deleted.',
              ),
            ),
          );
        }
        // Refresh the list after deletion
        await _fetchSections();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error deleting section: $e')));
        }
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  // 🎯 NEW: Builds the clean menu button for section actions
  Widget _buildSectionActionsMenu(Section section) {
    // Disable the menu while loading/deleting
    if (_isLoading) {
      return const Icon(Icons.more_vert, color: Colors.grey);
    }

    return PopupMenuButton<String>(
      onSelected: (String result) {
        if (result == 'delete') {
          _deleteSection(section);
        } else if (result == 'report') {
          // Optional: You could add a quick link to the report here
          // Example: Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => SectionReportScreen(sectionId: section.id!)));
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              Icon(
                Icons.delete_forever,
                color: Color.fromARGB(255, 160, 70, 64),
              ),
              SizedBox(width: 8),
              Text(
                'Delete Section',
                style: TextStyle(color: Color.fromARGB(255, 160, 70, 64)),
              ),
            ],
          ),
        ),
      ],
      // This is the clean, subtle icon
      icon: const Icon(Icons.more_vert),
    );
  }

  @override
  Widget build(BuildContext context) {
    // This is the corrected way to access the AuthService
    final authService = Provider.of<AuthService>(context, listen: false);

    final scaffold = Scaffold(
      backgroundColor: AppThemes.teacherBackground,
      appBar: AppBar(
        backgroundColor: AppThemes.teacherPrimary,
        title: const Text(
          'Teacher Home',
          style: TextStyle(color: Color.fromARGB(255, 239, 233, 233)),
        ),
        iconTheme: const IconThemeData(
          color: Color.fromARGB(255, 235, 228, 228),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              authService.logout();
            },
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: AppThemes.teacherBackground,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const DrawerHeader(
              decoration: BoxDecoration(color: AppThemes.teacherPrimary),
              child: Text(
                'Teacher Dashboard',
                style: TextStyle(
                  color: Color.fromARGB(255, 241, 234, 234),
                  fontSize: 24,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.group_add),
              title: const Text('Manage Sections & Students'),
              subtitle: const Text('Create sections or add students'),
              onTap: () {
                Navigator.pop(context);
                _openSectionManagement();
              },
            ),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Student Records'),
              subtitle: const Text('Search and correct student IDs/names'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const TeacherStudentRecordsScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Scan QR to Import Section'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).pushNamed(QRScannerScreen.routeName);
              },
            ),

            // ... (Drawer items remain the same)
            ListTile(
              leading: const Icon(
                Icons.analytics_outlined,
                color: AppThemes.teacherSecondary,
              ),
              title: const Text('View Section Reports'),
              subtitle: const Text('Class-wide attendance statistics'),
              onTap: () {
                Navigator.pop(context); // Close the drawer
                Navigator.of(context).pushNamed(SectionReportScreen.routeName);
              },
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('View All Attendance History'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(
                  context,
                ).pushNamed(AttendanceHistoryScreen.routeName);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.settings,
                color: AppThemes.teacherPrimary,
              ),
              title: const Text('Settings & Utilities'),
              onTap: () {
                Navigator.pop(context); // Close the drawer
                Navigator.of(context).pushNamed(SettingsScreen.routeName);
              },
            ),

            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () {
                authService.logout();
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _sections.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'No sections yet. Create a section and add students, or import a section with a QR code.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _openSectionManagement,
                      icon: const Icon(Icons.group_add),
                      label: const Text('Create Section / Add Students'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchSections,
              child: ListView.builder(
                itemCount: _sections.length,
                itemBuilder: (ctx, index) {
                  final section = _sections[index];
                  return Card(
                    color: AppThemes.teacherSurface,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.folder_shared,
                        size: 40,
                        color: AppThemes.teacherPrimary,
                      ),
                      title: Text(
                        section.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text('Semester: ${section.semester}'),

                      // 🎯 MODIFIED: Use the clean action menu
                      trailing: _buildSectionActionsMenu(section),

                      onTap: () {
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (ctx) =>
                                    TakeAttendanceScreen(section: section),
                              ),
                            )
                            .then((_) => _fetchSections());
                      },
                    ),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openSectionManagement,
        icon: const Icon(Icons.group_add),
        label: const Text('Manage Sections'),
      ),
    );
    return AppThemes.teacher(context, scaffold);
  }
}
