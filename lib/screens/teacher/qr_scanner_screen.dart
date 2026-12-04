// lib/screens/qr_scanner_screen.dart

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/services/student_enrollment_rules.dart';
import 'package:attendant/widgets/confirm_existing_students_dialog.dart';
import 'package:attendant/theme/app_themes.dart';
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
      final decodedData = jsonDecode(code);
      if (decodedData is! Map<String, dynamic>) {
        throw const FormatException('QR code must contain a JSON object.');
      }

      final sectionName = decodedData['section_name'];
      final semester = decodedData['semester'];
      final classType = decodedData['class_type'];
      final studentsData = decodedData['students'];

      if (sectionName is! String || sectionName.trim().isEmpty) {
        throw const FormatException('QR code is missing the section name.');
      }
      if (semester is! String || semester.trim().isEmpty) {
        throw const FormatException(
          'QR code is missing the semester. Generate a new QR code and try again.',
        );
      }
      if (classType is! String ||
          (classType != 'Theory' && classType != 'Lab')) {
        throw const FormatException('QR code has an invalid class type.');
      }
      if (studentsData is! List || studentsData.isEmpty) {
        throw const FormatException('QR code contains no student records.');
      }

      final studentsToSave = <Student>[];
      final studentIds = <String>[];
      for (final studentData in studentsData) {
        if (studentData is! Map<String, dynamic>) {
          throw const FormatException('QR code contains an invalid student.');
        }

        final studentId = studentData['id'];
        final studentName = studentData['name'];
        if (studentId is! String ||
            studentId.trim().isEmpty ||
            studentName is! String ||
            studentName.trim().isEmpty) {
          throw const FormatException(
            'QR code contains a student without a valid ID and name.',
          );
        }
        if (!Student.hasValidId(studentId)) {
          throw const FormatException(
            'QR code contains a student with an invalid ID.',
          );
        }
        if (!Student.hasValidName(studentName)) {
          throw const FormatException(
            'QR code contains a student with an invalid name.',
          );
        }

        studentIds.add(studentId);
        studentsToSave.add(
          Student(id: studentId.trim(), name: studentName.trim()),
        );
      }

      final duplicateIds = findDuplicateStudentIds(studentIds);
      if (duplicateIds.isNotEmpty) {
        throw FormatException(
          'QR code contains duplicate student IDs: ${duplicateIds.join(', ')}.',
        );
      }

      final existingSections = await db.getSections();
      Section? section;
      for (final existingSection in existingSections) {
        if (existingSection.name == sectionName &&
            existingSection.semester == semester) {
          section = existingSection;
          break;
        }
      }

      final existingStudents = await db.getStudentsByIds(
        studentsToSave.map((student) => student.id),
      );
      final currentSectionId = section?.id;
      final currentSectionStudents = currentSectionId == null
          ? <Student>[]
          : await db.getStudentsBySectionAndClass(currentSectionId, classType);
      final currentEnrollmentIds = currentSectionStudents
          .map((student) => student.id)
          .toSet();
      final studentsToReuse = existingStudents.values
          .where((student) => !currentEnrollmentIds.contains(student.id))
          .toList();
      if (!mounted) return;
      final confirmed = await confirmExistingStudents(
        context: context,
        students: studentsToReuse,
        target: '"$sectionName" ($semester, $classType)',
      );
      if (!mounted) return;
      if (!confirmed) {
        setState(() => _isScanned = false);
        return;
      }

      final sectionId =
          section?.id ??
          await db.insertSection(
            Section(name: sectionName.trim(), semester: semester.trim()),
          );
      if (sectionId == null || sectionId == 0) {
        throw Exception('Could not create or find the imported section.');
      }

      // Replace the roster for the class type selected in the QR code.
      await db.bulkInsertEnrollments_Overwrite(studentsToSave, sectionId, [
        classType,
      ]);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully imported section "$sectionName" ($semester, $classType) with ${studentsToSave.length} students.',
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
      if (mounted) {
        setState(() {
          _isScanned = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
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
    return AppThemes.teacher(context, scaffold);
  }
}
