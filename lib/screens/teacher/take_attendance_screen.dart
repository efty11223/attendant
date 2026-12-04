// lib/screens/take_attendance_screen.dart

import 'package:flutter/material.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/screens/teacher/student_history_screen.dart';
import 'package:attendant/models/attendance_record.dart';
import 'package:attendant/theme/app_themes.dart';

class TakeAttendanceScreen extends StatefulWidget {
  final Section section;

  const TakeAttendanceScreen({super.key, required this.section});

  @override
  State<TakeAttendanceScreen> createState() => _TakeAttendanceScreenState();
}

class _TakeAttendanceScreenState extends State<TakeAttendanceScreen> {
  final db = DatabaseHelper.instance;
  List<Student> _students = [];
  Map<String, bool> _attendanceStatus = {};
  bool _isLoading = true;
  DateTime _selectedDate = DateTime.now();

  // 1. ADDED: State to track the selected class type
  String _selectedClassType = 'Theory';

  @override
  void initState() {
    super.initState();
    _fetchStudentsAndAttendance();
  }

  Future<void> _fetchStudentsAndAttendance() async {
    // Ensure section ID is not null before proceeding
    final sectionId = widget.section.id;
    if (sectionId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: Section ID is missing.')),
        );
      }
      setState(() => _isLoading = false);
      return;
    }

    setState(() {
      _isLoading = true;
      _students = [];
      _attendanceStatus = {};
    });

    // UPDATED: Use the new method to get students filtered by section AND class type
    final studentsData = await db.getStudentsBySectionAndClass(
      sectionId,
      _selectedClassType, // NEW: Pass the selected class type
    );

    final formattedDate = _selectedDate.toString().split(' ')[0];

    // UPDATED: Use the new method to get attendance filtered by section, date AND class type
    final attendanceData = await db.getAttendanceForDateAndClass(
      sectionId,
      _selectedClassType, // NEW: Pass the selected class type
      formattedDate,
    );

    final List<Student> fetchedStudents = studentsData;
    final Map<String, bool> fetchedAttendance = {};

    for (var student in fetchedStudents) {
      final recordIndex = attendanceData.indexWhere(
        (a) => a['student_id'] == student.id,
      );

      bool isPresent;
      if (recordIndex != -1) {
        // Attendance record exists: use its value
        isPresent = attendanceData[recordIndex]['is_present'] == 1;
      } else {
        // New attendance starts absent; teachers mark attending students present.
        isPresent = false;
      }
      fetchedAttendance[student.id] = isPresent;
    }

    setState(() {
      _students = fetchedStudents;
      _attendanceStatus = fetchedAttendance;
      _isLoading = false;
    });
  }

  void _toggleAttendance(String studentId) {
    setState(() {
      _attendanceStatus[studentId] = !(_attendanceStatus[studentId] ?? false);
    });
  }

  Future<void> _saveAttendance() async {
    final List<AttendanceRecord> records = [];
    final formattedDate = _selectedDate.toString().split(' ')[0];
    final sectionId = widget.section.id!; // Assert not null here

    _attendanceStatus.forEach((studentId, isPresent) {
      records.add(
        AttendanceRecord(
          studentId: studentId,
          sectionId: sectionId,
          aDate: formattedDate,
          isPresent: isPresent,
          classType: _selectedClassType, // NEW: Include the selected class type
        ),
      );
    });

    await db.insertOrUpdateAttendance(records);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Attendance saved successfully!')),
      );
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _fetchStudentsAndAttendance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text('${widget.section.name} Attendance'),
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: _saveAttendance),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    children: [
                      // Date Selector
                      Icon(
                        Icons.calendar_today,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => _selectDate(context),
                        child: Text(
                          'Date: ${_selectedDate.toLocal().toString().split(' ')[0]}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      const Spacer(),

                      // 2. NEW: Class Type Dropdown
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedClassType,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                            ),
                            labelText: 'Class Type',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Theory',
                              child: Text('Theory'),
                            ),
                            DropdownMenuItem(value: 'Lab', child: Text('Lab')),
                          ],
                          onChanged: (String? newValue) {
                            if (newValue != null) {
                              setState(() {
                                _selectedClassType = newValue;
                              });
                              _fetchStudentsAndAttendance(); // Refetch students and attendance for new type
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                // Attendance List
                Expanded(
                  child: ListView.builder(
                    itemCount: _students.length,
                    itemBuilder: (context, index) {
                      final student = _students[index];
                      // Default to true (present) if status is missing
                      final isPresent = _attendanceStatus[student.id] ?? true;
                      return ListTile(
                        leading: Checkbox(
                          value: isPresent,
                          onChanged: (bool? value) {
                            if (value != null) {
                              _toggleAttendance(student.id);
                            }
                          },
                        ),
                        title: Text(student.name),
                        subtitle: Text('ID: ${student.id}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.history),
                          onPressed: () {
                            // NOTE: Since StudentHistoryScreen now requires sectionId,
                            // we pass it via arguments or directly to the constructor
                            // if you update your routing.
                            // For simplicity, sticking to the original argument passing style:
                            Navigator.of(context).pushNamed(
                              StudentHistoryScreen.routeName,
                              arguments: student,
                            );
                          },
                        ),
                        onTap: () => _toggleAttendance(student.id),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
    return AppThemes.teacher(context, scaffold);
  }
}
