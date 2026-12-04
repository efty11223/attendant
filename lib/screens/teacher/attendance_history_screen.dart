// lib/screens/attendance_history_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart';
import 'package:attendant/theme/app_themes.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  static const routeName = '/attendance-history';

  const AttendanceHistoryScreen({super.key});

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  // 🎯 FIX 1: Declare the Singleton instance once as a class field (db)
  final db = DatabaseHelper.instance;

  List<Section> _sections = [];
  Section? _selectedSection;
  String? _selectedClassType; // ADDED: State for selected class type
  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _attendanceRecords =
      []; // student_id, student_name, is_present
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchSections();
  }

  Future<void> _fetchSections() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      // 🎯 FIX 2: Use the class field 'db' instead of declaring a new local variable
      final sectionsData = await db.getSections();
      setState(() {
        _sections = sectionsData;
        _isLoading = false;
        if (_sections.isEmpty) {
          _errorMessage =
              'No sections found. Please import a section using QR scanner.';
        } else {
          _selectedSection = _sections.first; // Auto-select first section
          // Do NOT auto-select class type, let the user choose
          // We will attempt a fetch, which will likely fail until class type is chosen.
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error loading sections: $e';
      });
    }
  }

  Future<void> _fetchAttendanceHistory() async {
    // UPDATED: Must have both section and class type selected
    if (_selectedSection == null || _selectedClassType == null) {
      setState(() {
        _attendanceRecords = [];
        _errorMessage = 'Please select both a Section and a Class Type.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _attendanceRecords = [];
      _errorMessage = null;
    });

    try {
      // 🎯 FIX 3: Removed the unnecessary local declaration 'final db = DatabaseHelper.instance;'
      // Now using the class field 'db'

      // UPDATED: Assuming your DB helper function is now `getAttendanceForDateAndClass`
      // and accepts the new `classType` parameter.
      final records = await db.getAttendanceForDateAndClass(
        _selectedSection!.id!,
        _selectedClassType!, // NEW: Pass the class type
        DateFormat('yyyy-MM-dd').format(_selectedDate),
      );

      setState(() {
        _attendanceRecords = records;
        _isLoading = false;
        if (_attendanceRecords.isEmpty) {
          _errorMessage =
              'No attendance records found for this date, section, and class type.';
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error loading attendance history: $e';
      });
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    DatePicker.showDatePicker(
      context,
      showTitleActions: true,
      minTime: DateTime(2000, 1, 1),
      maxTime: DateTime.now().add(const Duration(days: 30)),
      onConfirm: (date) {
        setState(() {
          _selectedDate = date;
        });
        _fetchAttendanceHistory(); // Refresh history for new date
      },
      currentTime: _selectedDate,
      locale: LocaleType.en,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(title: const Text('Attendance History')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // 1. Section Dropdown (Unchanged logic)
            DropdownButtonFormField<Section>(
              value: _selectedSection,
              decoration: const InputDecoration(
                labelText: 'Select Section',
                border: OutlineInputBorder(),
              ),
              items: _sections.map((Section section) {
                return DropdownMenuItem<Section>(
                  value: section,
                  child: Text(section.name),
                );
              }).toList(),
              onChanged: (Section? newValue) {
                setState(() {
                  _selectedSection = newValue;
                });
                _fetchAttendanceHistory(); // Fetch history for new section
              },
              validator: (value) {
                if (value == null) {
                  return 'Please select a section.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 2. Class Type Dropdown (NEW)
            DropdownButtonFormField<String>(
              value: _selectedClassType,
              decoration: const InputDecoration(
                labelText: 'Select Class Type',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'Theory', child: Text('Theory')),
                DropdownMenuItem(value: 'Lab', child: Text('Lab')),
              ],
              onChanged: (String? newValue) {
                setState(() {
                  _selectedClassType = newValue;
                });
                _fetchAttendanceHistory(); // Fetch history for new class type
              },
              validator: (value) {
                if (value == null) {
                  return 'Please select a class type.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 3. Date Selection (Unchanged)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Selected Date: ${DateFormat('yyyy-MM-dd').format(_selectedDate)}',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _selectDate(context),
                  icon: const Icon(Icons.calendar_today),
                  label: const Text('Change Date'),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ... (Rest of the code remains the same)
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 20.0,
                          columns: const [
                            DataColumn(
                              label: Text(
                                'Name',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'ID',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'Status',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                          rows: _attendanceRecords.map((record) {
                            final studentName = record['student_name'] ?? 'N/A';
                            final studentId = record['student_id'] ?? 'N/A';
                            final attendanceValue = record['is_present'];
                            final bool? isPresent = attendanceValue == null
                                ? null
                                : attendanceValue == 1;
                            final status = isPresent == null
                                ? 'Not recorded'
                                : isPresent
                                ? 'Present'
                                : 'Absent';
                            final statusColor = isPresent == null
                                ? Colors.grey
                                : isPresent
                                ? Colors.green
                                : Colors.red;

                            return DataRow(
                              cells: [
                                DataCell(Text(studentName)),
                                DataCell(Text(studentId)),
                                DataCell(
                                  Text(
                                    status,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
    return AppThemes.teacher(context, scaffold);
  }
}
