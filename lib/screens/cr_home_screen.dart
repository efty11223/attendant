// lib/screens/cr_home_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:attendant/services/auth_service.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/screens/cr/enroll_students_screen.dart';
import 'package:attendant/screens/cr/qr_generation_screen.dart';
import 'package:attendant/screens/cr/manage_students_screen.dart';
import 'package:attendant/screens/bulk_import_screen.dart'; // <--- CORRECTED IMPORT

class CRHomeScreen extends StatefulWidget {
  static const routeName = '/cr-home';

  const CRHomeScreen({super.key});

  @override
  State<CRHomeScreen> createState() => _CRHomeScreenState();
}

class _CRHomeScreenState extends State<CRHomeScreen> {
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

  // NEW FUNCTION: Prompts user to choose Theory or Lab before managing students
  void _showManageStudentsOptions(Section section) {
    showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          title: Text('Manage Students for ${section.name}'),
          children: <Widget>[
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context, 'Theory');
              },
              child: const Text('Theory Class Students'),
            ),
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context, 'Lab');
              },
              child: const Text('Lab Class Students'),
            ),
          ],
        );
      },
    ).then((classType) {
      if (classType != null) {
        // Only navigate if a class type was selected
        Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (ctx) => ManageStudentsScreen(
                  section: section,
                  classType: classType, // Pass the selected class type
                ),
              ),
            )
            .then((_) => _fetchSections());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('CR Home'),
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
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const DrawerHeader(
              decoration: BoxDecoration(
                color: Color.fromARGB(209, 78, 112, 140),
              ),
              child: Text(
                'CR Dashboard',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.add_box),
              title: const Text('Manage Sections'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context)
                    .pushNamed(EnrollStudentsScreen.routeName)
                    .then((_) => _fetchSections());
              },
            ),

            // 🚀 NEW: BULK IMPORT OPTION
            ListTile(
              leading: const Icon(Icons.cloud_upload),
              title: const Text('Bulk Import Students (CSV)'),
              onTap: () {
                Navigator.pop(context); // Close the drawer
                Navigator.of(context).pushNamed(BulkImportScreen.routeName);
              },
            ),

            // END NEW
            ListTile(
              leading: const Icon(Icons.qr_code),
              title: const Text('Generate QR for Section'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).pushNamed(QRGenerationScreen.routeName);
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
          ? const Center(child: CircularProgressIndicator()) // 1. If Loading
          : _sections
                .isEmpty // 2. If Not Loading, check if empty
          ? const Center(
              // 3. If Empty, show message (FIXED)
              child: Text(
                'No sections found. Add a section using the button below.',
                textAlign: TextAlign.center,
              ),
            )
          : RefreshIndicator(
              // 4. If Not Empty, show the list
              onRefresh: _fetchSections,
              child: ListView.builder(
                itemCount: _sections.length,
                itemBuilder: (ctx, index) {
                  final section = _sections[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.class_, size: 40),
                      title: Text(
                        section.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text('ID: ${section.id}'),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () {
                        // Call the new function to select class type
                        _showManageStudentsOptions(section);
                      },
                    ),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context)
              .pushNamed(EnrollStudentsScreen.routeName)
              .then((_) => _fetchSections());
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
