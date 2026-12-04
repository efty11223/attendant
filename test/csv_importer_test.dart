import 'package:flutter_test/flutter_test.dart';
import 'package:attendant/services/csv_importer.dart';

void main() {
  test('preserves leading zeros in numeric student IDs', () {
    final result = CsvImporter.parseStudents(
      'Student ID,Student Name\n00123,Ada Lovelace',
      7,
    );

    expect(result.issues, isEmpty);
    expect(result.students.single.id, '00123');
    expect(result.students.single.name, 'Ada Lovelace');
  });

  test('reports invalid rows instead of treating a partial CSV as valid', () {
    final result = CsvImporter.parseStudents(
      'Student ID,Student Name\n'
      '00123,Ada Lovelace\n'
      'id-2,Grace Hopper\n'
      '456,789\n'
      ',No ID\n'
      '789,\n'
      '1000,Extra,Column',
      7,
    );

    expect(result.students.map((student) => student.id), ['00123']);
    expect(result.issues.map((issue) => issue.rowNumber), [3, 4, 5, 6, 7]);
    expect(result.issues[0].message, contains('digits only'));
    expect(result.issues[1].message, contains('only digits'));
    expect(result.issues.last.message, contains('Expected 2 columns'));
  });

  test('rejects files without the expected header', () {
    final result = CsvImporter.parseStudents('00123,Ada Lovelace', 7);

    expect(result.students, isEmpty);
    expect(result.issues.single.rowNumber, 1);
    expect(result.issues.single.message, contains('Expected header columns'));
  });
}
