// lib/screens/student_history_screen.dart

import 'package:flutter/material.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/services/database_helper.dart';

class StudentHistoryScreen extends StatefulWidget {
  static const routeName = '/student-history';

  final Student student;

  // Note: Assuming the Student object passed here contains a non-null sectionId
  const StudentHistoryScreen({super.key, required this.student});

  @override
  State<StudentHistoryScreen> createState() => _StudentHistoryScreenState();
}

class _StudentHistoryScreenState extends State<StudentHistoryScreen> {
  final dbHelper = DatabaseHelper();
  List<Map<String, dynamic>> _attendanceRecords = [];
  bool _isLoading = true;
  String _selectedClassType = 'Theory'; // Default to 'Theory'

  @override
  void initState() {
    super.initState();
    _fetchAttendanceHistory();
  }

  Future<void> _fetchAttendanceHistory() async {
    setState(() {
      _isLoading = true;
      _attendanceRecords = [];
    });

    // FIX: Use the null assertion operator '!' on sectionId to assert it is not null.
    final records = await dbHelper.getStudentAttendanceHistoryByClass(
      widget.student.id,
      widget.student.sectionId!, // <-- FIX APPLIED HERE
      _selectedClassType,
    );

    setState(() {
      _attendanceRecords = records;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.student.name}\'s Attendance')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Dropdown to select class type
            DropdownButtonFormField<String>(
              value: _selectedClassType,
              decoration: const InputDecoration(
                labelText: 'View History For',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'Theory', child: Text('Theory Class')),
                DropdownMenuItem(value: 'Lab', child: Text('Lab Class')),
              ],
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedClassType = newValue;
                  });
                  _fetchAttendanceHistory(); // Refetch history
                }
              },
            ),
            const SizedBox(height: 16),

            // Attendance List
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _attendanceRecords.isEmpty
                ? Expanded(
                    child: Center(
                      child: Text(
                        'No attendance records found for this student in the $_selectedClassType class.',
                      ),
                    ),
                  )
                : Expanded(
                    child: ListView.builder(
                      itemCount: _attendanceRecords.length,
                      itemBuilder: (context, index) {
                        final record = _attendanceRecords[index];
                        final date = record['date'];
                        final isPresent = record['is_present'] == 1;

                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 0,
                            vertical: 8,
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isPresent
                                  ? Colors.green
                                  : Colors.red,
                              child: Icon(
                                isPresent ? Icons.check : Icons.close,
                                color: Colors.white,
                              ),
                            ),
                            title: Text(
                              date,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text('Class: $_selectedClassType'),
                            trailing: Text(
                              isPresent ? 'Present' : 'Absent',
                              style: TextStyle(
                                color: isPresent ? Colors.green : Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
