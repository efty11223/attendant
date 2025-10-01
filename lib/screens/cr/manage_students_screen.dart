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
  final db = DatabaseHelper.instance;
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
    // FIX 1: Corrected the database helper instance name from '_dbHelper' to 'db'.
    final studentsData = await db.getStudentsBySectionAndClass(
      widget.section.id!,
      widget.classType,
    );
    setState(() {
      _students = studentsData;
      _isLoading = false;
    });
  }

  // FIX 2: Added function to handle student deletion (removing enrollment record).
  Future<void> _deleteEnrollment(String studentId, String studentName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Removal'),
        content: Text(
          'Are you sure you want to remove $studentName (ID: $studentId) from the ${widget.section.name} - ${widget.classType} enrollment?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _isLoading = true;
      });

      try {
        // Assuming DatabaseHelper has a method to delete the specific enrollment record.
        await db.deleteEnrollment(
          widget.section.id!,
          widget.classType,
          studentId,
        );

        // Refresh the list after successful deletion
        await _fetchStudents();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Student $studentName removed from ${widget.section.name} - ${widget.classType}.',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to remove enrollment: $e')),
          );
        }
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _addStudent() {
    // Placeholder for navigation to add new students
    print(
      'Adding new student to section: ${widget.section.name} - ${widget.classType}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Students in ${widget.section.name} (${widget.classType})'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _students.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'No students enrolled in this section and class type.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: _addStudent,
                      icon: const Icon(Icons.group_add),
                      label: const Text('Add Students'),
                    ),
                  ],
                ),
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
                          // FIX 3: Connect delete button to the implemented logic
                          _deleteEnrollment(student.id, student.name);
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
