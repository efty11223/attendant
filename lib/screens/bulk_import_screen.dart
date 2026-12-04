// lib/screens/bulk_import_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:attendant/services/csv_importer.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/section.dart'; // 🎯 NEW: Import Section model
import 'package:attendant/widgets/confirm_existing_students_dialog.dart';

class BulkImportScreen extends StatefulWidget {
  static const routeName = '/bulk-import';
  const BulkImportScreen({super.key});

  @override
  State<BulkImportScreen> createState() => _BulkImportScreenState();
}

class _BulkImportScreenState extends State<BulkImportScreen> {
  // 🎯 Use the DatabaseHelper Singleton instance
  final dbHelper = DatabaseHelper.instance;

  final List<String> _targetClassTypes = const ['Theory', 'Lab'];

  // 🎯 REPLACE: Hardcoded Section ID
  // int _targetSectionId = 1;

  String _statusMessage = 'Select a CSV file to import student data.';
  bool _isLoading = false;

  // 🎯 NEW: State variables for Section selection
  List<Section> _sections = [];
  Section? _selectedSection;

  @override
  void initState() {
    super.initState();
    _fetchSections();
  }

  // 🎯 NEW: Function to fetch all existing sections
  Future<void> _fetchSections() async {
    setState(() {
      _isLoading = true;
      _statusMessage = 'Loading sections...';
    });
    try {
      final sectionsData = await dbHelper.getSections();
      setState(() {
        _sections = sectionsData;
        // Select the first section by default, if available
        if (_sections.isNotEmpty) {
          _selectedSection = _sections.first;
        }
        _statusMessage = _sections.isEmpty
            ? 'No sections found. Please create one before bulk import.'
            : 'Select a section and a CSV file to import student data.';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Error loading sections: ${e.toString()}';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _showCsvIssues(List<CsvRowIssue> issues) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('CSV not imported'),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Fix the rows below and try again. No roster changes were made.',
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: issues.length,
                  itemBuilder: (context, index) {
                    final issue = issues[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text('Row ${issue.rowNumber}: ${issue.message}'),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndImportFile() async {
    if (_selectedSection == null) {
      setState(() {
        _statusMessage = '❌ Please select a target section first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = 'Picking file...';
    });

    try {
      // 1. Pick File
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'CSV'], // Only allow CSV files
        withData: true, // We need the file content
      );

      if (result == null || result.files.single.bytes == null) {
        setState(() {
          _statusMessage = 'File selection cancelled or failed.';
          _isLoading = false;
        });
        return;
      }

      final PlatformFile file = result.files.single;
      setState(
        () => _statusMessage = 'File selected: ${file.name}. Parsing...',
      );

      // 2. Parse CSV Data
      final String csvData = utf8.decode(file.bytes!);
      // Use the ID of the selected section
      final int targetSectionId = _selectedSection!.id!;
      final parsedCsv = CsvImporter.parseStudents(csvData, targetSectionId);

      if (parsedCsv.issues.isNotEmpty) {
        setState(() {
          _statusMessage =
              '❌ Import stopped: ${parsedCsv.issues.length} invalid row(s). No data was changed.';
          _isLoading = false;
        });
        await _showCsvIssues(parsedCsv.issues);
        return;
      }

      if (parsedCsv.students.isEmpty) {
        setState(
          () => _statusMessage = 'No student records found after the header.',
        );
        _isLoading = false;
        return;
      }

      final students = parsedCsv.students;
      final existingStudents = await dbHelper.getStudentsByIds(
        students.map((student) => student.id),
      );
      final currentTheoryStudents = await dbHelper.getStudentsBySectionAndClass(
        targetSectionId,
        'Theory',
      );
      final currentLabStudents = await dbHelper.getStudentsBySectionAndClass(
        targetSectionId,
        'Lab',
      );
      final currentTheoryIds = currentTheoryStudents
          .map((student) => student.id)
          .toSet();
      final currentLabIds = currentLabStudents
          .map((student) => student.id)
          .toSet();
      final alreadyInBothClasses = currentTheoryIds.intersection(currentLabIds);
      final studentsToReuse = existingStudents.values
          .where((student) => !alreadyInBothClasses.contains(student.id))
          .toList();
      if (!mounted) return;
      final confirmed = await confirmExistingStudents(
        context: context,
        students: studentsToReuse,
        target:
            '${_selectedSection!.name} - ${_selectedSection!.semester} (Theory and Lab)',
      );
      if (!mounted) return;
      if (!confirmed) {
        setState(() {
          _statusMessage = 'Import cancelled. No roster changes were made.';
          _isLoading = false;
        });
        return;
      }

      setState(
        () => _statusMessage =
            'Found ${students.length} student(s). Importing to ${_selectedSection!.name} (${_targetClassTypes.join(' & ')})...',
      );

      // 3. Import to Database - Use the single, atomic bulk insert function
      await dbHelper.bulkInsertEnrollments_Overwrite(
        students,
        targetSectionId,
        _targetClassTypes, // Pass the list of ['Theory', 'Lab']
      );

      // Final status message
      setState(() {
        _statusMessage =
            '✅ Successfully imported ${students.length} students to Section ${_selectedSection!.name} for all components.';
        _isLoading = false;
      });
    } catch (e) {
      print('Import Error: $e');
      setState(() {
        _statusMessage = '❌ An error occurred during import: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 244, 247, 246),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 244, 247, 246),
        title: const Text('Bulk Student Import'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // 🎯 NEW: Section Selection Dropdown
              DropdownButtonFormField<Section>(
                decoration: const InputDecoration(
                  labelText: 'Target Section',
                  border: OutlineInputBorder(),
                ),
                value: _selectedSection,
                items: _sections.map((section) {
                  return DropdownMenuItem<Section>(
                    value: section,
                    child: Text('${section.name} - ${section.semester}'),
                  );
                }).toList(),
                onChanged: _isLoading
                    ? null
                    : (Section? newValue) {
                        setState(() {
                          _selectedSection = newValue;
                          // Reset status when section changes
                          _statusMessage =
                              'Select a CSV file to import student data.';
                        });
                      },
                validator: (value) =>
                    value == null ? 'Please select a section.' : null,
              ),
              const SizedBox(height: 30),

              ElevatedButton.icon(
                // Disable if loading OR no section is selected
                onPressed: (_isLoading || _selectedSection == null)
                    ? null
                    : _pickAndImportFile,
                icon: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.0,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.upload_file),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                  child: Text(
                    _isLoading ? 'Processing...' : 'Select CSV File',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _statusMessage.startsWith('❌')
                      ? Colors.red
                      : Colors.green.shade800,
                ),
              ),
              const SizedBox(height: 40),
              const Text(
                'File Format Requirement:\nColumn 1: Student ID\nColumn 2: Student Name\n(Must have a header row and be comma-separated)',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
