// lib/screens/teacher_home_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:attendant/services/auth_service.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/screens/teacher/take_attendance_screen.dart';
import 'package:attendant/screens/teacher/qr_scanner_screen.dart';
import 'package:attendant/screens/teacher/attendance_history_screen.dart';
// 🎯 NEW IMPORT: Import the screen we just created
import 'package:attendant/screens/section_report_screen.dart';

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
    setState(() {
      _sections = sectionsData;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // This is the corrected way to access the AuthService
    final authService = Provider.of<AuthService>(context, listen: false);

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 225, 218, 216),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(230, 86, 64, 60),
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
        backgroundColor: const Color.fromARGB(255, 225, 218, 216),
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const DrawerHeader(
              decoration: BoxDecoration(color: Color.fromARGB(230, 86, 64, 60)),
              child: Text(
                'Teacher Dashboard',
                style: TextStyle(
                  color: Color.fromARGB(255, 241, 234, 234),
                  fontSize: 24,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Scan QR to Import Section'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).pushNamed(QRScannerScreen.routeName);
              },
            ),
            // 🎯 NEW LIST TILE: Link to the Section Report Screen
            ListTile(
              leading: const Icon(
                Icons.analytics_outlined,
                color: Color.fromARGB(251, 190, 169, 107),
              ),
              title: const Text('View Section Reports'),
              subtitle: const Text('Class-wide attendance statistics'),
              onTap: () {
                Navigator.pop(context); // Close the drawer
                // Navigate to the new report screen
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
          ? const Center(
              child: Text(
                'No sections found. Please scan a QR code to import student data.',
                textAlign: TextAlign.center,
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchSections,
              child: ListView.builder(
                itemCount: _sections.length,
                itemBuilder: (ctx, index) {
                  final section = _sections[index];
                  return Card(
                    color: const Color.fromARGB(255, 233, 226, 224),
                    margin: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.folder_shared,
                        size: 40,
                        color: Color.fromARGB(255, 86, 64, 60),
                      ),
                      title: Text(
                        section.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text('Tap to take attendance'),
                      trailing: const Icon(Icons.arrow_forward_ios),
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
    );
  }
}
