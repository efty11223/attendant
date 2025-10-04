// lib/screens/qr_scanner_screen.dart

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
  final db = DatabaseHelper.instance; // Use singleton instance

  // Define the class types that a full section QR import should enroll into
  final List<String> _importClassTypes = const ['Theory', 'Lab'];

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

    // Set flag to prevent further scans before processing begins
    setState(() {
      _isScanned = true;
    });

    final String code = barcodes.first.rawValue!;
    debugPrint('Barcode found! $code');

    try {
      final Map<String, dynamic> qrData = jsonDecode(code);
      final int sectionId = qrData['section_id'];
      final String sectionName = qrData['section_name'];
      final String semester = qrData['semester'];
      final List<dynamic> studentsData = qrData['students'];

      // 1. Insert or Update the Section
      // The section is required as a parent record
      await db.insertSection(
        Section(id: sectionId, name: sectionName, semester: semester),
      );

      // 2. Prepare student data (Note: sectionId is ignored by the Student model now)
      final List<Student> studentsToSave = studentsData.map((s) {
        return Student(
          id: s['id'],
          name: s['name'],
          // sectionId is removed here as it's no longer part of the global Student model's primary concern
        );
      }).toList();

      if (studentsToSave.isEmpty) {
        throw Exception('QR Code contains no valid student records.');
      }

      // 3. 🚀 CRITICAL FIX: Use bulkInsertEnrollments
      // This single atomic call handles:
      // a) Upserting students into the global students table.
      // b) Deleting old enrollments for this section/class type.
      // c) Inserting new enrollments for ALL specified class types ('Theory' & 'Lab').
      await db.bulkInsertEnrollments_Overwrite(
        studentsToSave,
        sectionId,
        _importClassTypes, // Enroll into both 'Theory' and 'Lab'
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Successfully imported section "$sectionName" with ${studentsToSave.length} students enrolled in ${_importClassTypes.join(' & ')}.',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop(); // Go back to teacher home
      }
    } catch (e) {
      debugPrint('QR Import Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Failed to import QR data: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      // Re-enable scanning on error
      setState(() {
        _isScanned = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR Code - Bulk Import')),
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
              child: Center(
                child: Text(
                  _isScanned
                      ? 'Processing imported data...'
                      : 'Position the QR code within the frame to import a new section.',
                  style: const TextStyle(color: Colors.white, fontSize: 18),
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
