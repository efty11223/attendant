class Section {
  int? id; // Primary key, auto-incremented by SQLite
  String name;
  String semester;

  Section({this.id, required this.name, required this.semester});

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name, 'semester': semester};
  }

  factory Section.fromMap(Map<String, dynamic> map) {
    return Section(
      id: map['id'] as int,
      name: map['name'] as String,
      semester: map['semester'] as String,
    );
  }
}
