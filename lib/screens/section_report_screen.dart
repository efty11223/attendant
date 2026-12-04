// lib/screens/section_report_screen.dart

import 'package:flutter/material.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/theme/app_themes.dart';

class SectionReportScreen extends StatefulWidget {
  static const routeName = '/section-report';
  const SectionReportScreen({super.key});

  @override
  State<SectionReportScreen> createState() => _SectionReportScreenState();
}

class _SectionReportScreenState extends State<SectionReportScreen> {
  final dbHelper = DatabaseHelper.instance;

  // --- State Variables ---
  List<Section> _sections = [];
  Section? _selectedSection;
  final List<String> _classTypes = ['Theory', 'Lab'];
  String? _selectedClassType;

  List<Map<String, dynamic>> _reportData = [];
  bool _isLoading = false;
  String _statusMessage =
      'Select a section and class type to generate the report.';

  // --- Sorting State ---
  int _sortColumnIndex = 0; // 0 for Name, 1 for Percentage
  bool _isAscending =
      true; // ASC for Name (A-Z), DESC for Percentage (Highest-Lowest)

  @override
  void initState() {
    super.initState();
    _fetchSections();
  }

  // 1. Fetch available Sections for the dropdown
  Future<void> _fetchSections() async {
    setState(() => _isLoading = true);
    try {
      final sectionsData = await dbHelper.getSections();
      setState(() {
        _sections = sectionsData;
        _selectedSection = _sections.isNotEmpty ? _sections.first : null;
        _selectedClassType = _classTypes.first;
      });
      // Automatically load the report if sections exist
      if (_selectedSection != null) {
        _generateReport();
      } else {
        _statusMessage = 'No sections found. Please create one.';
      }
    } catch (e) {
      _statusMessage = 'Error loading sections: ${e.toString()}';
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // 2. Call the new complex DatabaseHelper method
  Future<void> _generateReport() async {
    if (_selectedSection == null || _selectedClassType == null) return;

    setState(() {
      _isLoading = true;
      _reportData = [];
      _statusMessage = 'Generating report...';
    });

    try {
      final data = await dbHelper.getSectionAttendanceSummary(
        _selectedSection!.id!,
        _selectedClassType!,
      );

      setState(() {
        _reportData = data;
        _sortReport(initial: true); // Sort initial data
        if (_reportData.isEmpty) {
          _statusMessage =
              'No students or attendance records found for this component.';
        } else {
          _statusMessage = 'Report generated successfully.';
        }
      });
    } catch (e) {
      _statusMessage = 'Error generating report: ${e.toString()}';
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // 3. Sorting Logic for the DataTable
  void _onSort(int columnIndex, bool ascending) {
    if (columnIndex == 0) {
      // Sort by Name
      _reportData.sort((a, b) {
        final nameA = a['student_name'] as String;
        final nameB = b['student_name'] as String;
        return ascending ? nameA.compareTo(nameB) : nameB.compareTo(nameA);
      });
    } else if (columnIndex == 1) {
      // Sort by Percentage (Highest is best, so descending is natural)
      _reportData.sort((a, b) {
        final percentageA = a['percentage'] as double;
        final percentageB = b['percentage'] as double;
        return ascending
            ? percentageA.compareTo(percentageB)
            : percentageB.compareTo(percentageA);
      });
    }

    setState(() {
      _sortColumnIndex = columnIndex;
      _isAscending = ascending;
    });
  }

  void _sortReport({bool initial = false}) {
    // Initial sort is by Percentage (column 1) Descending (highest percentage first)
    _sortColumnIndex = 1;
    _isAscending = false;
    _onSort(_sortColumnIndex, _isAscending);
  }

  // Helper to build the data rows for the DataTable
  List<DataRow> _buildDataRows() {
    return _reportData.map<DataRow>((studentData) {
      final String studentName = studentData['student_name'] as String;
      final int totalClasses = studentData['total_classes'] as int;
      final int presentCount = studentData['present_count'] as int;
      final double percentage = studentData['percentage'] as double? ?? 0.0;

      final color = percentage < 75.0
          ? Colors.red.shade700
          : Colors.green.shade700;
      final percentageText = totalClasses == 0
          ? 'N/A'
          : '${percentage.toStringAsFixed(1)}%';

      return DataRow(
        cells: [
          DataCell(Text(studentName)),
          DataCell(
            Text(
              percentageText,
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
          ),
          DataCell(
            Text(
              '$presentCount / $totalClasses',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
        ],
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(title: const Text('Section Attendance Report')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                // Section Selection
                Expanded(
                  child: DropdownButtonFormField<Section>(
                    decoration: const InputDecoration(labelText: 'Section'),
                    value: _selectedSection,
                    items: _sections.map((section) {
                      return DropdownMenuItem<Section>(
                        value: section,
                        child: Text(section.name),
                      );
                    }).toList(),
                    onChanged: (Section? newValue) {
                      setState(() {
                        _selectedSection = newValue;
                        _generateReport();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 16),
                // Class Type Selection
                Expanded(
                  child: DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'Component'),
                    value: _selectedClassType,
                    items: _classTypes.map((type) {
                      return DropdownMenuItem<String>(
                        value: type,
                        child: Text(type),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedClassType = newValue;
                        _generateReport();
                      });
                    },
                  ),
                ),
              ],
            ),
          ),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: CircularProgressIndicator(),
              ),
            ),

          if (!_isLoading && _reportData.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(_statusMessage, textAlign: TextAlign.center),
            ),

          if (!_isLoading && _reportData.isNotEmpty)
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      sortColumnIndex: _sortColumnIndex,
                      sortAscending: _isAscending,
                      columns: [
                        DataColumn(
                          label: const Text(
                            'Student Name',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onSort: _onSort,
                        ),
                        DataColumn(
                          label: const Text(
                            'Attd. %',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                          onSort: _onSort,
                        ),
                        const DataColumn(
                          label: Text(
                            'P / Total',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          numeric: true,
                        ),
                      ],
                      rows: _buildDataRows(),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return AppThemes.teacher(context, scaffold);
  }
}
