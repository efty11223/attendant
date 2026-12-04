import 'package:flutter/material.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/models/student_record_status.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/theme/app_themes.dart';
import 'package:attendant/widgets/edit_student_record_dialog.dart';

class TeacherStudentRecordsScreen extends StatefulWidget {
  const TeacherStudentRecordsScreen({super.key});

  @override
  State<TeacherStudentRecordsScreen> createState() =>
      _TeacherStudentRecordsScreenState();
}

class _TeacherStudentRecordsScreenState
    extends State<TeacherStudentRecordsScreen> {
  final _db = DatabaseHelper.instance;
  final _searchController = TextEditingController();
  List<Student> _students = [];
  Map<String, StudentRecordStatus> _statuses = {};
  bool _isLoading = true;
  String? _errorMessage;

  List<Student> get _filteredStudents {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _students;

    return _students
        .where(
          (student) =>
              student.id.toLowerCase().contains(query) ||
              student.name.toLowerCase().contains(query),
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _fetchStudents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchStudents() async {
    setState(() => _isLoading = true);
    try {
      final students = await _db.getAllStudents();
      final statuses = await _db.getStudentRecordStatuses();
      if (!mounted) return;
      setState(() {
        _students = students;
        _statuses = statuses;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load student records: $e';
      });
    }
  }

  Future<void> _editStudent(Student student) async {
    try {
      final result = await editStudentRecordFromDialog(
        context: context,
        student: student,
      );
      if (result == null || !mounted) return;

      if (result == StudentRecordUpdateResult.updated) {
        await _fetchStudents();
        if (!mounted) return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(studentRecordUpdateMessage(result))),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update student: $e')));
      }
    }
  }

  String _statusDescription(StudentRecordStatus? status) {
    if (status == null) return 'Record status unavailable.';
    if (status.canDelete) {
      return 'No enrollments or attendance history. Safe to delete.';
    }

    final enrollmentDescription = status.enrollmentCount == 0
        ? 'Not currently enrolled'
        : 'Enrolled in ${status.enrollmentCount} class ${status.enrollmentCount == 1 ? 'roster' : 'rosters'}';
    final attendanceDescription = status.attendanceCount == 0
        ? 'no attendance history'
        : '${status.attendanceCount} attendance ${status.attendanceCount == 1 ? 'record' : 'records'}';
    return '$enrollmentDescription, $attendanceDescription.';
  }

  Future<void> _deleteUnusedStudent(Student student) async {
    final status = _statuses[student.id];
    if (status == null || !status.canDelete) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete unused student record?'),
        content: Text(
          'Delete ${student.name} (ID: ${student.id})? This record has no enrollments or attendance history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final result = await _db.deleteStudentRecordIfUnused(student.id);
      if (!mounted) return;
      if (result == StudentRecordDeletionResult.deleted) {
        await _fetchStudents();
      }
      if (!mounted) return;

      final message = switch (result) {
        StudentRecordDeletionResult.deleted => 'Student record deleted.',
        StudentRecordDeletionResult.studentNotFound =>
          'This student record no longer exists.',
        StudentRecordDeletionResult.hasEnrollments =>
          'The record has an enrollment and was not deleted.',
        StudentRecordDeletionResult.hasAttendanceHistory =>
          'The record has attendance history and was not deleted.',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to delete record: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredStudents = _filteredStudents;
    final scaffold = Scaffold(
      appBar: AppBar(title: const Text('Student Records')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Search by student name or ID',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'Name and ID corrections apply across all sections. Attendance history is preserved.',
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _fetchStudents,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : filteredStudents.isEmpty
                ? Center(
                    child: Text(
                      _students.isEmpty
                          ? 'No student records found.'
                          : 'No students match your search.',
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _fetchStudents,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: filteredStudents.length,
                      itemBuilder: (context, index) {
                        final student = filteredStudents[index];
                        final status = _statuses[student.id];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 6,
                          ),
                          child: ListTile(
                            title: Text(student.name),
                            subtitle: Text(
                              'ID: ${student.id}\n${_statusDescription(status)}',
                            ),
                            isThreeLine: true,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Edit student record',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _editStudent(student),
                                ),
                                if (status?.canDelete == true)
                                  IconButton(
                                    tooltip: 'Delete unused student record',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                    ),
                                    onPressed: () =>
                                        _deleteUnusedStudent(student),
                                  ),
                              ],
                            ),
                            onTap: () => _editStudent(student),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
    return AppThemes.teacher(context, scaffold);
  }
}
