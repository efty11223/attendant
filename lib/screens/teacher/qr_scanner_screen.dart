import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/models/section.dart';
import 'dart:convert'; // For jsonDecode

class QRScannerScreen extends StatefulWidget {
  static const routeName = '/qr-scanner';

  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  MobileScannerController cameraController = MobileScannerController();
  bool _isScanned = false;

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture barcodeCapture) async {
    // The onDetect callback may fire multiple times. We use a flag to prevent multiple processing.
    if (_isScanned) {
      return;
    }

    final List<Barcode> barcodes = barcodeCapture.barcodes;
    if (barcodes.isEmpty || barcodes.first.rawValue == null) {
      debugPrint('Failed to scan Barcode');
      return;
    }

    _isScanned = true; // Set flag to prevent further scans

    final String code = barcodes.first.rawValue!;
    debugPrint('Barcode found! $code');

    try {
      final Map<String, dynamic> qrData = jsonDecode(code);
      final int sectionId = qrData['section_id'];
      final String sectionName = qrData['section_name'];
      final String semester = qrData['semester']; // Corrected: Get the semester
      final List<dynamic> studentsData = qrData['students'];

      final dbHelper = DatabaseHelper();

      // Corrected: First, insert or update the section with the new semester field.
      // The insertSection method expects a Section object directly.
      await dbHelper.insertSection(
        Section(id: sectionId, name: sectionName, semester: semester),
      );

      // Corrected: Then, insert the students.
      // The insertStudents method expects a List<Student>.
      final List<Student> studentsToSave = studentsData.map((s) {
        return Student(
          id: s['id'],
          name: s['name'],
          sectionId: sectionId, // Link students to this section
        );
      }).toList();

      await dbHelper.insertStudents(studentsToSave);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully imported section "$sectionName" with ${studentsToSave.length} students!',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop(); // Go back to teacher home
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to import QR data: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      _isScanned = false; // Allow re-scan on error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR Code')),
      body: Column(
        children: <Widget>[
          Expanded(
            flex: 4,
            child: MobileScanner(
              controller: cameraController,
              onDetect: _onDetect,
            ),
          ),
          Expanded(
            flex: 1,
            child: Container(
              color: Colors.black,
              child: const Center(
                child: Text(
                  'Position the QR code within the frame',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
