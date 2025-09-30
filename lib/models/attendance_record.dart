// lib/models/attendance_record.dart
class AttendanceRecord {
  String studentId;
  int sectionId;
  String classType; // NEW FIELD
  String aDate; // Format: YYYY-MM-DD
  bool isPresent; // true for present, false for absent

  AttendanceRecord({
    required this.studentId,
    required this.sectionId,
    required this.classType, // REQUIRED
    required this.aDate,
    required this.isPresent,
  });

  Map<String, dynamic> toMap() {
    return {
      'student_id': studentId,
      'section_id': sectionId,
      'class_type': classType, // ADDED
      'a_Date': aDate,
      'is_present': isPresent ? 1 : 0,
    };
  }

  factory AttendanceRecord.fromMap(Map<String, dynamic> map) {
    return AttendanceRecord(
      studentId: map['student_id'] as String,
      sectionId: map['section_id'] as int,
      classType: map['class_type'] as String, // ADDED
      aDate: map['a_date'] as String,
      isPresent: map['is_present'] == 1,
    );
  }
}
