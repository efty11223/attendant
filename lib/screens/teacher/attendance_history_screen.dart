import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  static const routeName = '/attendance-history';

  const AttendanceHistoryScreen({super.key});

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  List<Section> _sections = [];
  Section? _selectedSection;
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
      final dbHelper = DatabaseHelper();
      final sectionsData = await dbHelper.getSections();
      setState(() {
        _sections = sectionsData.map((e) => Section.fromMap(e)).toList();
        _isLoading = false;
        if (_sections.isEmpty) {
          _errorMessage =
              'No sections found. Please import a section using QR scanner.';
        } else {
          _selectedSection = _sections.first; // Auto-select first section
          _fetchAttendanceHistory();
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
    if (_selectedSection == null) return;

    setState(() {
      _isLoading = true;
      _attendanceRecords = [];
      _errorMessage = null;
    });

    try {
      final dbHelper = DatabaseHelper();
      final records = await dbHelper.getAttendanceForDate(
        _selectedSection!.id!,
        DateFormat('yyyy-MM-dd').format(_selectedDate),
      );
      setState(() {
        _attendanceRecords = records;
        _isLoading = false;
        if (_attendanceRecords.isEmpty) {
          _errorMessage =
              'No attendance records found for this date and section.';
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
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance History')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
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
                            final isPresent = record['is_present'] == 1;
                            final status = isPresent ? 'Present' : 'Absent';
                            final statusColor = isPresent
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
  }
}
