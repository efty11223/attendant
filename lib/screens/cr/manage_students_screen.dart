import 'package:flutter/material.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/services/database_helper.dart';

class ManageStudentsScreen extends StatefulWidget {
  static const routeName = '/manage-students';
  final Section section;
  final String classType;

  const ManageStudentsScreen({
    super.key,
    required this.section,
    required this.classType,
  });

  @override
  State<ManageStudentsScreen> createState() => _ManageStudentsScreenState();
}

class _ManageStudentsScreenState extends State<ManageStudentsScreen> {
  final _dbHelper = DatabaseHelper();
  List<Student> _students = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchStudents();
  }

  Future<void> _fetchStudents() async {
    setState(() {
      _isLoading = true;
    });
    final studentsData = await _dbHelper.getStudentsBySectionAndClass(
      widget.section.id!,
      widget.classType,
    );
    setState(() {
      _students = studentsData;
      _isLoading = false;
    });
  }

  void _addStudent() {
    // This will open a dialog or a new screen to add a student
    // For now, we'll just log it
    print('Adding new student to section: ${widget.section.name}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Students in ${widget.section.name}')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _students.isEmpty
          ? const Center(
              child: Text(
                'No students enrolled in this section.',
                textAlign: TextAlign.center,
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchStudents,
              child: ListView.builder(
                itemCount: _students.length,
                itemBuilder: (ctx, index) {
                  final student = _students[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    child: ListTile(
                      title: Text(student.name),
                      subtitle: Text('ID No: ${student.id}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          // Delete student logic will go here
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addStudent,
        child: const Icon(Icons.add),
      ),
    );
  }
}
