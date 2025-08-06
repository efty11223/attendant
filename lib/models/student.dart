class Student {
  String id; // Student ID (e.g., Roll Number), used as primary key
  String name;
  int sectionId; // Foreign key to Section

  Student({required this.id, required this.name, required this.sectionId});

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name, 'section_id': sectionId};
  }

  factory Student.fromMap(Map<String, dynamic> map) {
    return Student(
      id: map['id'] as String,
      name: map['name'] as String,
      sectionId: map['section_id'] as int,
    );
  }
}
