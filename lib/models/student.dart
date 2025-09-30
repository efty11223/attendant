// lib/models/student.dart
class Student {
  final String id;
  final String name;
  final int? sectionId; // CHANGED: Made nullable (optional)

  Student({
    required this.id,
    required this.name,
    this.sectionId, // Removed 'required'
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      // We only include sectionId if it's present, but the DB helper now ignores it
      // when inserting into the main 'students' table.
      'section_id': sectionId,
    };
  }

  factory Student.fromMap(Map<String, dynamic> map) {
    return Student(
      id: map['id'] as String,
      name: map['name'] as String,
      // Handle potential missing 'section_id' safely
      sectionId: map['section_id'] as int?,
    );
  }
}
