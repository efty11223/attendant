import 'package:attendant/services/student_enrollment_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finds repeated IDs after trimming whitespace', () {
    expect(findDuplicateStudentIds([' 00123 ', '00123', '456', '456']), {
      '00123',
      '456',
    });
  });

  test('preserves distinct IDs including leading zeros', () {
    expect(findDuplicateStudentIds(['00123', '123']), isEmpty);
  });
}
