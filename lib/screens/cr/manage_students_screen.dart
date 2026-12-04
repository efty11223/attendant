import 'package:flutter/material.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/widgets/confirm_existing_students_dialog.dart';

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
    if (!mounted) return;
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

  Future<void> _addStudent() async {
    final sectionId = widget.section.id;
    if (sectionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot add a student without a section.'),
        ),
      );
      return;
    }

    final student = await showDialog<Student>(
      context: context,
      builder: (_) => _AddStudentDialog(
        sectionName: widget.section.name,
        classType: widget.classType,
      ),
    );
    if (student == null || !mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      if (_students.any((enrolled) => enrolled.id == student.id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${student.id} is already enrolled in this ${widget.classType} class.',
            ),
          ),
        );
        return;
      }

      final existingStudent = (await db.getStudentsByIds([
        student.id,
      ]))[student.id];
      if (existingStudent != null) {
        if (!mounted) return;
        final confirmed = await confirmExistingStudents(
          context: context,
          students: [existingStudent],
          target: '${widget.section.name} - ${widget.classType}',
        );
        if (!confirmed || !mounted) return;
      }

      final studentToEnroll = existingStudent ?? student;
      final insertedCount = await db.addStudentsToEnrollments(
        [studentToEnroll],
        sectionId,
        [widget.classType],
      );
      final studentsData = await db.getStudentsBySectionAndClass(
        sectionId,
        widget.classType,
      );

      if (!mounted) return;
      setState(() {
        _students = studentsData;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            insertedCount > 0
                ? 'Added ${studentToEnroll.name} to ${widget.section.name} - ${widget.classType}.'
                : '${studentToEnroll.name} is already enrolled in this class.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to add student: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _editStudent(Student currentStudent) async {
    final updatedStudent = await showDialog<Student>(
      context: context,
      builder: (_) => _EditStudentDialog(student: currentStudent),
    );
    if (updatedStudent == null || !mounted) return;
    if (updatedStudent.id == currentStudent.id &&
        updatedStudent.name == currentStudent.name) {
      return;
    }

    if (updatedStudent.id != currentStudent.id) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirm ID correction'),
          content: Text(
            'Change ${currentStudent.id} to ${updatedStudent.id} across all sections? Enrollment and attendance history will be preserved.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Update ID'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isLoading = true);
    try {
      final result = await db.updateStudentRecord(
        currentId: currentStudent.id,
        updatedStudent: updatedStudent,
      );
      if (!mounted) return;

      if (result == StudentRecordUpdateResult.updated) {
        final studentsData = await db.getStudentsBySectionAndClass(
          widget.section.id!,
          widget.classType,
        );
        if (!mounted) return;
        setState(() => _students = studentsData);
      }

      final message = switch (result) {
        StudentRecordUpdateResult.updated =>
          updatedStudent.id == currentStudent.id
              ? 'Student details updated.'
              : 'Student ID updated across sections; attendance history was preserved.',
        StudentRecordUpdateResult.unchanged => 'No student details changed.',
        StudentRecordUpdateResult.studentNotFound =>
          'This student record no longer exists. Refresh and try again.',
        StudentRecordUpdateResult.studentIdAlreadyInUse =>
          'That ID already belongs to another student. No changes were made.',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update student: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit student',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _editStudent(student),
                          ),
                          IconButton(
                            tooltip: 'Remove from this class',
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () =>
                                _deleteEnrollment(student.id, student.name),
                          ),
                        ],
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

class _AddStudentDialog extends StatefulWidget {
  final String sectionName;
  final String classType;

  const _AddStudentDialog({required this.sectionName, required this.classType});

  @override
  State<_AddStudentDialog> createState() => _AddStudentDialogState();
}

class _AddStudentDialogState extends State<_AddStudentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop(
      Student(id: _idController.text.trim(), name: _nameController.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text('Add Student to ${widget.sectionName} (${widget.classType})'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _idController,
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Student ID'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a student ID.';
                }
                if (!Student.hasValidId(value)) {
                  return 'Student ID must contain digits only.';
                }
                return null;
              },
            ),
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Student Name'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a student name.';
                }
                if (!Student.hasValidName(value)) {
                  return 'Enter a name, not a numeric ID.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}

class _EditStudentDialog extends StatefulWidget {
  final Student student;

  const _EditStudentDialog({required this.student});

  @override
  State<_EditStudentDialog> createState() => _EditStudentDialogState();
}

class _EditStudentDialogState extends State<_EditStudentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _idController;
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _idController = TextEditingController(text: widget.student.id);
    _nameController = TextEditingController(text: widget.student.name);
  }

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop(
      Student(id: _idController.text.trim(), name: _nameController.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Edit Student'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _idController,
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Student ID'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a student ID.';
                }
                if (!Student.hasValidId(value)) {
                  return 'Student ID must contain digits only.';
                }
                return null;
              },
            ),
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Student Name'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a student name.';
                }
                if (!Student.hasValidName(value)) {
                  return 'Enter a name, not a numeric ID.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            const Text(
              "Name changes apply across all sections. Correcting the ID also updates this student's enrollments and attendance history.",
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
