// lib/screens/student_history_screen.dart

import 'package:flutter/material.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/theme/app_themes.dart';

class StudentHistoryScreen extends StatefulWidget {
  static const routeName = '/student-history';

  final Student student;

  // Note: Assuming the Student object passed here contains a non-null sectionId
  const StudentHistoryScreen({super.key, required this.student});

  @override
  State<StudentHistoryScreen> createState() => _StudentHistoryScreenState();
}

class _StudentHistoryScreenState extends State<StudentHistoryScreen> {
  final db = DatabaseHelper.instance;
  List<Map<String, dynamic>> _attendanceRecords = [];
  bool _isLoading = true;
  String _selectedClassType = 'Theory'; // Default to 'Theory'

  @override
  void initState() {
    super.initState();
    if (widget.student.sectionId == null) {
      // Optionally navigate back or show a fatal error message
      // debugPrint('FATAL ERROR: Student object missing sectionId.');
      _isLoading = false; // Stop loading state
      return;
    }
    _fetchAttendanceHistory();
  }

  Future<void> _fetchAttendanceHistory() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _attendanceRecords = [];
    });

    try {
      final records = await db.getStudentAttendanceHistoryByClass(
        widget.student.id,
        widget.student.sectionId!,
        _selectedClassType,
      );

      if (!mounted) return;

      setState(() {
        _attendanceRecords = records;
        _isLoading = false;
      });
    } catch (e) {
      // Handle error logging here if needed
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        // Optionally show a snackbar error message
      });
    }
  }

  // 🎯 NEW: Helper to calculate the attendance summary
  Map<String, double> _calculateSummary() {
    if (_attendanceRecords.isEmpty) {
      return {'total': 0, 'present': 0, 'percentage': 0.0};
    }

    final int totalRecords = _attendanceRecords.length;
    final int totalPresent = _attendanceRecords
        .where((record) => record['is_present'] == 1)
        .length;

    final double percentage = (totalPresent / totalRecords) * 100;

    return {
      'total': totalRecords.toDouble(),
      'present': totalPresent.toDouble(),
      'percentage': percentage,
    };
  }

  @override
  Widget build(BuildContext context) {
    final summary = _calculateSummary();
    final double percentage = summary['percentage']!;
    final int totalClasses = summary['total']!.toInt();
    final int totalPresent = summary['present']!.toInt();

    final scaffold = Scaffold(
      appBar: AppBar(title: Text('${widget.student.name}\'s Attendance')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // 1. Dropdown to select class type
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

            // 2. 🎯 NEW: Percentage Summary Card
            if (!_isLoading && totalClasses > 0)
              Card(
                elevation: 4,
                color: percentage >= 75
                    ? Colors.green.shade50
                    : Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildSummaryItem(
                        'Attended',
                        '$totalPresent/$totalClasses',
                        Icons.school,
                        Theme.of(context).colorScheme.primary,
                      ),
                      _buildSummaryItem(
                        'Percentage',
                        '${percentage.toStringAsFixed(1)}%',
                        Icons.percent,
                        percentage >= 75 ? Colors.green : Colors.red,
                        isLarge: true,
                      ),
                    ],
                  ),
                ),
              ),

            if (!_isLoading && totalClasses == 0)
              const SizedBox(height: 16), // Space even if no records
            // 3. Attendance List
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
                        final date = record['a_date'];
                        final isPresent = record['is_present'] == 1;

                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 0,
                            vertical: 4,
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
    return AppThemes.teacher(context, scaffold);
  }

  // 🎯 NEW: Helper Widget for Summary Items
  Widget _buildSummaryItem(
    String label,
    String value,
    IconData icon,
    Color color, {
    bool isLarge = false,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: isLarge ? 24 : 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}
