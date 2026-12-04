import 'package:csv/csv.dart';
import 'package:attendant/models/student.dart';

class CsvRowIssue {
  final int rowNumber;
  final String message;

  const CsvRowIssue({required this.rowNumber, required this.message});
}

class CsvImportResult {
  final List<Student> students;
  final List<CsvRowIssue> issues;

  const CsvImportResult({required this.students, required this.issues});
}

class CsvImporter {
  static CsvImportResult parseStudents(String csvData, int sectionId) {
    final students = <Student>[];
    final issues = <CsvRowIssue>[];
    final eol = csvData.contains('\r\n') ? '\r\n' : '\n';
    final rows = CsvToListConverter(
      shouldParseNumbers: false,
      eol: eol,
    ).convert(csvData);

    if (rows.isEmpty) {
      return const CsvImportResult(
        students: [],
        issues: [CsvRowIssue(rowNumber: 1, message: 'Missing CSV header row.')],
      );
    }

    final headers = rows.first
        .map(
          (cell) =>
              cell.toString().replaceFirst('\uFEFF', '').trim().toLowerCase(),
        )
        .toList();
    const idHeaders = {'student id', 'student_id', 'studentid', 'id'};
    const nameHeaders = {'student name', 'student_name', 'studentname', 'name'};
    if (headers.length != 2 ||
        !idHeaders.contains(headers[0]) ||
        !nameHeaders.contains(headers[1])) {
      return const CsvImportResult(
        students: [],
        issues: [
          CsvRowIssue(
            rowNumber: 1,
            message: 'Expected header columns: Student ID, Student Name.',
          ),
        ],
      );
    }

    final seenIds = <String, int>{};
    for (var index = 1; index < rows.length; index++) {
      final row = rows[index];
      final rowNumber = index + 1;
      if (row.every((cell) => cell.toString().trim().isEmpty)) {
        continue;
      }

      if (row.length != 2) {
        issues.add(
          CsvRowIssue(
            rowNumber: rowNumber,
            message: 'Expected 2 columns, found ${row.length}.',
          ),
        );
        continue;
      }

      final studentId = row[0].toString().trim();
      final studentName = row[1].toString().trim();
      final rowIssues = <String>[];

      if (studentId.isEmpty) {
        rowIssues.add('Student ID is empty');
      } else if (!Student.hasValidId(studentId)) {
        rowIssues.add('Student ID must contain digits only');
      }

      if (studentName.isEmpty) {
        rowIssues.add('Student name is empty');
      } else if (!Student.hasValidName(studentName)) {
        rowIssues.add('Student name cannot be only digits');
      }

      if (rowIssues.isEmpty) {
        final firstSeenRow = seenIds[studentId];
        if (firstSeenRow != null) {
          rowIssues.add(
            'Duplicate student ID (first used on row $firstSeenRow)',
          );
        } else {
          seenIds[studentId] = rowNumber;
        }
      }

      if (rowIssues.isNotEmpty) {
        issues.add(
          CsvRowIssue(rowNumber: rowNumber, message: rowIssues.join('; ')),
        );
        continue;
      }

      students.add(
        Student(id: studentId, name: studentName, sectionId: sectionId),
      );
    }

    return CsvImportResult(students: students, issues: issues);
  }
}
