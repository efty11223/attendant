// lib/services/csv_importer.dart

import 'package:csv/csv.dart';
import 'package:attendant/models/student.dart';

// Assuming you have a Student model defined elsewhere, otherwise define a simple one

class CsvImporter {
  // Method to parse the raw CSV string into a list of Student objects
  static List<Student> parseStudents(String csvData, int sectionId) {
    final List<Student> students = [];

    // Use the csv package to convert the string to a list of lists (rows and columns)
    final List<List<dynamic>> rowsAsListOfLists = const CsvToListConverter()
        .convert(csvData);

    // Skip the header row (index 0) if it exists
    for (int i = 1; i < rowsAsListOfLists.length; i++) {
      final row = rowsAsListOfLists[i];

      // 🎯 CRITICAL FIX: Only check for length, then use toString() to handle any type
      if (row.length >= 2) {
        // Safely convert and trim the values
        final studentId = row[0].toString().trim();
        final studentName = row[1].toString().trim();

        // Final check to ensure the values are not empty
        if (studentId.isNotEmpty && studentName.isNotEmpty) {
          students.add(
            Student(id: studentId, name: studentName, sectionId: sectionId),
          );
        } else {
          // You can remove this print later, but keep it for debugging now
          print('Skipping row $i: Data fields are empty after trimming.');
        }
      } else {
        // This will catch rows with only one column
        print('Skipping invalid row: $row');
      }
    }
    return students;
  }
}
