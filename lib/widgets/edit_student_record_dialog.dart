import 'package:flutter/material.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/services/database_helper.dart';

Future<StudentRecordUpdateResult?> editStudentRecordFromDialog({
  required BuildContext context,
  required Student student,
}) async {
  final updatedStudent = await showDialog<Student>(
    context: context,
    builder: (_) => _EditStudentDialog(student: student),
  );
  if (!context.mounted) return null;
  if (updatedStudent == null) return null;

  if (updatedStudent.id == student.id && updatedStudent.name == student.name) {
    return StudentRecordUpdateResult.unchanged;
  }

  if (updatedStudent.id != student.id) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm ID correction'),
        content: Text(
          'Change ${student.id} to ${updatedStudent.id} across all sections? Enrollment and attendance history will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Update ID'),
          ),
        ],
      ),
    );
    if (confirmed != true) return null;
  }

  return DatabaseHelper.instance.updateStudentRecord(
    currentId: student.id,
    updatedStudent: updatedStudent,
  );
}

String studentRecordUpdateMessage(StudentRecordUpdateResult result) {
  return switch (result) {
    StudentRecordUpdateResult.updated =>
      'Student record updated. Existing enrollments and attendance history are intact.',
    StudentRecordUpdateResult.unchanged => 'No student details changed.',
    StudentRecordUpdateResult.studentNotFound =>
      'This student record no longer exists. Refresh and try again.',
    StudentRecordUpdateResult.studentIdAlreadyInUse =>
      'That ID already belongs to another student. No changes were made.',
  };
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
