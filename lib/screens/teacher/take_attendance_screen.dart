import 'package:flutter/material.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/screens/teacher/student_history_screen.dart';
import 'package:attendant/models/attendance_record.dart';

class TakeAttendanceScreen extends StatefulWidget {
  final Section section;

  const TakeAttendanceScreen({super.key, required this.section});

  @override
  State<TakeAttendanceScreen> createState() => _TakeAttendanceScreenState();
}

class _TakeAttendanceScreenState extends State<TakeAttendanceScreen> {
  final dbHelper = DatabaseHelper();
  List<Student> _students = [];
  Map<String, bool> _attendanceStatus = {};
  bool _isLoading = true;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchStudentsAndAttendance();
  }

  Future<void> _fetchStudentsAndAttendance() async {
    setState(() {
      _isLoading = true;
    });

    final studentsData = await dbHelper.getStudentsBySection(
      widget.section.id!,
    );
    final formattedDate = _selectedDate.toString().split(' ')[0];
    final attendanceData = await dbHelper.getAttendanceForDate(
      widget.section.id!,
      formattedDate,
    );

    final List<Student> fetchedStudents = studentsData;
    final Map<String, bool> fetchedAttendance = {};

    for (var student in fetchedStudents) {
      final record = attendanceData.firstWhere(
        (a) => a['student_id'] == student.id,
        orElse: () => {'is_present': -1}, // -1 means no record found
      );
      // Default to present if no record exists
      fetchedAttendance[student.id] =
          record['is_present'] == 1 || record['is_present'] == -1;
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
    // Corrected: Create a list of AttendanceRecord objects
    final List<AttendanceRecord> records = [];
    final formattedDate = _selectedDate.toString().split(' ')[0];

    _attendanceStatus.forEach((studentId, isPresent) {
      records.add(
        AttendanceRecord(
          studentId: studentId,
          sectionId: widget.section.id!,
          date: formattedDate,
          isPresent: isPresent,
        ),
      );
    });

    // This line is now correct, as 'records' is the right type
    await dbHelper.insertOrUpdateAttendance(records);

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
    return Scaffold(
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
                      const Icon(Icons.calendar_today, color: Colors.blue),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => _selectDate(context),
                        child: Text(
                          'Date: ${_selectedDate.toLocal().toString().split(' ')[0]}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _students.length,
                    itemBuilder: (context, index) {
                      final student = _students[index];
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
                          icon: const Icon(Icons.history, color: Colors.blue),
                          onPressed: () {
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
  }
}
