import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static Database? _database;
  static const String dbName = 'attendant.db'; // Updated database name
  static const int dbVersion = 1;

  // Table names
  static const String tableSections = 'sections';
  static const String tableStudents = 'students';
  static const String tableAttendance = 'attendance';

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await initDb();
    return _database!;
  }

  Future<Database> initDb() async {
    String path = join(await getDatabasesPath(), dbName);
    return await openDatabase(path, version: dbVersion, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    // Create Sections table
    await db.execute('''
      CREATE TABLE $tableSections(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    // Create Students table
    await db.execute('''
      CREATE TABLE $tableStudents(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        section_id INTEGER NOT NULL,
        FOREIGN KEY (section_id) REFERENCES $tableSections (id) ON DELETE CASCADE
      )
    ''');

    // Create Attendance table
    await db.execute('''
      CREATE TABLE $tableAttendance(
        student_id TEXT NOT NULL,
        section_id INTEGER NOT NULL,
        date TEXT NOT NULL, -- YYYY-MM-DD format
        is_present INTEGER NOT NULL, -- 0 for absent, 1 for present
        PRIMARY KEY (student_id, section_id, date),
        FOREIGN KEY (student_id) REFERENCES $tableStudents (id) ON DELETE CASCADE,
        FOREIGN KEY (section_id) REFERENCES $tableSections (id) ON DELETE CASCADE
      )
    ''');
  }

  // --- Section Operations ---
  Future<int> insertSection(Map<String, dynamic> section) async {
    final db = await database;
    return await db.insert(
      tableSections,
      section,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getSections() async {
    final db = await database;
    return await db.query(tableSections);
  }

  Future<Map<String, dynamic>?> getSectionById(int sectionId) async {
    final db = await database;
    List<Map<String, dynamic>> result = await db.query(
      tableSections,
      where: 'id = ?',
      whereArgs: [sectionId],
    );
    return result.isNotEmpty ? result.first : null;
  }

  Future<int> updateSection(Map<String, dynamic> section) async {
    final db = await database;
    return await db.update(
      tableSections,
      section,
      where: 'id = ?',
      whereArgs: [section['id']],
    );
  }

  Future<int> deleteSection(int id) async {
    final db = await database;
    return await db.delete(tableSections, where: 'id = ?', whereArgs: [id]);
  }

  // --- Student Operations ---
  Future<void> insertStudents(List<Map<String, dynamic>> students) async {
    final db = await database;
    for (var student in students) {
      await db.insert(
        tableStudents,
        student,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getStudentsBySection(int sectionId) async {
    final db = await database;
    return await db.query(
      tableStudents,
      where: 'section_id = ?',
      whereArgs: [sectionId],
      orderBy: 'name ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllStudents() async {
    final db = await database;
    return await db.query(tableStudents, orderBy: 'name ASC');
  }

  Future<int> updateStudent(Map<String, dynamic> student) async {
    final db = await database;
    return await db.update(
      tableStudents,
      student,
      where: 'id = ?',
      whereArgs: [student['id']],
    );
  }

  Future<int> deleteStudent(String id) async {
    final db = await database;
    return await db.delete(tableStudents, where: 'id = ?', whereArgs: [id]);
  }

  // --- Attendance Operations ---
  Future<void> insertOrUpdateAttendance(
    List<Map<String, dynamic>> attendanceRecords,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var record in attendanceRecords) {
        await txn.insert(
          tableAttendance,
          record,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> getAttendanceForDate(
    int sectionId,
    String date,
  ) async {
    final db = await database;
    return await db.rawQuery(
      '''
      SELECT s.id as student_id, s.name as student_name, a.is_present
      FROM $tableStudents s
      LEFT JOIN $tableAttendance a ON s.id = a.student_id AND s.section_id = a.section_id AND a.date = ?
      WHERE s.section_id = ?
      ORDER BY s.name ASC
    ''',
      [date, sectionId],
    );
  }

  Future<List<Map<String, dynamic>>> getStudentAttendanceHistory(
    String studentId,
    int sectionId,
  ) async {
    final db = await database;
    return await db.query(
      tableAttendance,
      where: 'student_id = ? AND section_id = ?',
      whereArgs: [studentId, sectionId],
      orderBy: 'date DESC',
    );
  }
}
