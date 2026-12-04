import 'package:flutter/material.dart';
import 'package:attendant/models/student.dart';

Future<bool> confirmExistingStudents({
  required BuildContext context,
  required Iterable<Student> students,
  required String target,
}) async {
  final existingStudents = students.toList();
  if (existingStudents.isEmpty) return true;

  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Existing student IDs found'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add these existing students to $target? Their saved names will be kept.',
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: existingStudents.length,
                    itemBuilder: (context, index) {
                      final student = existingStudents[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(student.name),
                        subtitle: Text('ID: ${student.id}'),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Enroll existing'),
            ),
          ],
        ),
      ) ??
      false;
}
