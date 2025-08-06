import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:attendant/services/auth_service.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/screens/cr/enroll_students_screen.dart';
import 'package:attendant/screens/cr/qr_generation_screen.dart';
import 'package:attendant/screens/cr/manage_students_screen.dart'; // Import the new screen

class CRHomeScreen extends StatefulWidget {
  static const routeName = '/cr-home';

  const CRHomeScreen({super.key});

  @override
  State<CRHomeScreen> createState() => _CRHomeScreenState();
}

class _CRHomeScreenState extends State<CRHomeScreen> {
  final dbHelper = DatabaseHelper();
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
    final sectionsData = await dbHelper.getSections();
    setState(() {
      // Corrected line: Assign sectionsData directly.
      _sections = sectionsData;
      _isLoading = false;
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
              decoration: BoxDecoration(color: Colors.blue),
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
          ? const Center(child: CircularProgressIndicator())
          : _sections.isEmpty
          ? const Center(
              child: Text(
                'No sections found. Add a section using the button below.',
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
                        // This is the corrected code to navigate
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (ctx) =>
                                    ManageStudentsScreen(section: section),
                              ),
                            )
                            .then((_) => _fetchSections());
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
