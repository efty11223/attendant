import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert'; // For jsonEncode
import 'package:attendant/models/section.dart';
import 'package:attendant/services/database_helper.dart';

class QRGenerationScreen extends StatefulWidget {
  static const routeName = '/qr-generation';

  const QRGenerationScreen({super.key});

  @override
  State<QRGenerationScreen> createState() => _QRGenerationScreenState();
}

class _QRGenerationScreenState extends State<QRGenerationScreen> {
  List<Section> _sections = [];
  Section? _selectedSection;
  String _qrData = '';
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
    if (_selectedSection == null) {
      setState(() {
        _qrData = '';
        _errorMessage = 'Please select a section first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _qrData = '';
      _errorMessage = null;
    });

    try {
      final dbHelper = DatabaseHelper();
      final studentsData = await dbHelper.getStudentsBySection(
        _selectedSection!.id!,
      );
      if (studentsData.isEmpty) {
        setState(() {
          _errorMessage =
              'No students found for this section. Add students before generating QR.';
          _isLoading = false;
        });
        return;
      }

      final List<Map<String, dynamic>> studentListForQR = studentsData.map((
        sMap,
      ) {
        return {'id': sMap['id'], 'name': sMap['name']};
      }).toList();

      final Map<String, dynamic> dataToEncode = {
        'section_id': _selectedSection!.id,
        'section_name': _selectedSection!.name,
        'students': studentListForQR,
      };

      // Encode the entire object as a JSON string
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
    return Scaffold(
      appBar: AppBar(title: const Text('Generate QR Code for Section')),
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
            _isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _generateQrCode,
                    child: const Text('Generate QR Code'),
                  ),
            const SizedBox(height: 20),
            if (_errorMessage != null)
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            if (_qrData.isNotEmpty)
              Expanded(
                child: Center(
                  child: QrImageView(
                    data: _qrData,
                    version: QrVersions.auto,
                    size: 250.0,
                    gapless: false,
                    errorStateBuilder: (cxt, err) {
                      return Container(
                        child: Center(
                          child: Text(
                            'Uh oh! Something went wrong :($err)',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            if (_qrData.isNotEmpty)
              const Padding(
                padding: EdgeInsets.all(8.0),
                child: Text(
                  'Teacher can scan this QR code to import student list.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
