// lib/screens/cr/qr_generation_screen.dart

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';
import 'package:attendant/models/section.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/theme/app_themes.dart';

class QRGenerationScreen extends StatefulWidget {
  static const routeName = '/qr-generation';

  const QRGenerationScreen({super.key});

  @override
  State<QRGenerationScreen> createState() => _QRGenerationScreenState();
}

class _QRGenerationScreenState extends State<QRGenerationScreen> {
  // FIX 1: Define the DatabaseHelper singleton instance as a class field
  final db = DatabaseHelper.instance;

  List<Section> _sections = [];
  Section? _selectedSection;
  String? _selectedClassType;
  String _qrData = '';
  bool _isLoading = false;
  String? _errorMessage;

  final _formKey = GlobalKey<FormState>();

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
      // FIX 2: Use the class field 'db' instead of an undefined local variable
      final sectionsData = await db.getSections();
      setState(() {
        _sections = sectionsData;
        _isLoading = false;
        if (_sections.isEmpty) {
          _errorMessage =
              'No sections found. Please add sections and students first.';
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error loading sections: $e';
      });
    }
  }

  Future<void> _generateQrCode() async {
    // Validation is handled by the Form key now, but this provides a fallback UI error.
    if (_selectedSection == null || _selectedClassType == null) {
      setState(() {
        _qrData = '';
        // The Form validation handles the specific error messages for the fields.
        _errorMessage = 'Please select both a section and a class type.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _qrData = '';
      _errorMessage = null;
    });

    try {
      // FIX 3: Use the class field 'db' instead of creating a new instance
      final studentsData = await db.getStudentsBySectionAndClass(
        _selectedSection!.id!,
        _selectedClassType!,
      );

      if (studentsData.isEmpty) {
        setState(() {
          _errorMessage =
              'No students found for this section\'s $_selectedClassType class. Add students before generating QR.';
          _isLoading = false;
        });
        return;
      }

      final List<Map<String, dynamic>> studentListForQR = studentsData.map((
        student,
      ) {
        // Only including ID is sufficient for attendance marking
        return {'id': student.id, 'name': student.name};
      }).toList();

      // Include all necessary data in the QR payload
      final Map<String, dynamic> dataToEncode = {
        'section_id': _selectedSection!.id,
        'section_name': _selectedSection!.name,
        'semester': _selectedSection!.semester,
        'class_type': _selectedClassType,
        'students': studentListForQR,
      };

      String jsonData = jsonEncode(dataToEncode);

      setState(() {
        _qrData = jsonData;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error generating QR code: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(title: const Text('Generate QR Code for Section')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // 1. Section Dropdown
              DropdownButtonFormField<Section>(
                value: _selectedSection,
                decoration: const InputDecoration(
                  labelText: 'Select Section',
                  border: OutlineInputBorder(),
                ),
                items: _sections.map((Section section) {
                  return DropdownMenuItem<Section>(
                    value: section,
                    child: Text('${section.name} - ${section.semester}'),
                  );
                }).toList(),
                onChanged: (Section? newValue) {
                  setState(() {
                    _selectedSection = newValue;
                    _qrData = ''; // Clear QR when section changes
                    _errorMessage = null;
                  });
                },
                validator: (value) {
                  if (value == null) {
                    return 'Please select a section.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // 2. Class Type Dropdown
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
                    _qrData = ''; // Clear QR when type changes
                    _errorMessage = null;
                  });
                },
                validator: (value) {
                  if (value == null) {
                    return 'Please select a class type.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // 3. Generate Button
              _isLoading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          _generateQrCode();
                        }
                      },
                      child: const Text('Generate QR Code'),
                    ),

              const SizedBox(height: 20),

              // Error Message
              if (_errorMessage != null)
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),

              // QR View
              if (_qrData.isNotEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        QrImageView(
                          data: _qrData,
                          version: QrVersions.auto,
                          size: 250.0,
                          gapless: false,
                          errorStateBuilder: (cxt, err) {
                            return const Center(
                              child: Text(
                                'Uh oh! Something went wrong :(',
                                textAlign: TextAlign.center,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Section: ${_selectedSection!.name}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text('Class Type: $_selectedClassType'),
                      ],
                    ),
                  ),
                ),

              if (_qrData.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text(
                    'Teacher can scan this QR code to quickly load the student list for this specific class type and section.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return AppThemes.cr(context, scaffold);
  }
}
