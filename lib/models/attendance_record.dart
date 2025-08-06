class AttendanceRecord {
  String studentId;
  int sectionId;
  String date; // Format: YYYY-MM-DD
  bool isPresent; // true for present, false for absent

  AttendanceRecord({
    required this.studentId,
    required this.sectionId,
    required this.date,
    required this.isPresent,
  });

  Map<String, dynamic> toMap() {
    return {
      'student_id': studentId,
      'section_id': sectionId,
      'date': date,
      'is_present': isPresent ? 1 : 0, // SQLite stores boolean as INTEGER
    };
  }

  factory AttendanceRecord.fromMap(Map<String, dynamic> map) {
    return AttendanceRecord(
      studentId: map['student_id'] as String,
      sectionId: map['section_id'] as int,
      date: map['date'] as String,
      isPresent: map['is_present'] == 1,
    );
  }
}
