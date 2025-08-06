import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/models/attendance_record.dart';

class DatabaseHelper {
  static Database? _database;
  static const String dbName = 'attendant.db';
  static const int dbVersion = 2; // Incremented database version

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
    return await openDatabase(
      path,
      version: dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Create Sections table with the new 'semester' column
    await db.execute('''
      CREATE TABLE $tableSections(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        semester TEXT NOT NULL,
        UNIQUE(name, semester)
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

  // Add onUpgrade method to handle database changes
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add the 'semester' column to the 'sections' table
      await db.execute(
        'ALTER TABLE $tableSections ADD COLUMN semester TEXT NOT NULL DEFAULT \'unknown\'',
      );
      // Update the unique constraint
      await db.execute(
        'CREATE UNIQUE INDEX name_semester_unique ON $tableSections(name, semester)',
      );
    }
  }

  // --- Section Operations ---
  Future<int?> insertSection(Section section) async {
    final db = await database;
    try {
      return await db.insert(
        tableSections,
        section.toMap(),
        conflictAlgorithm: ConflictAlgorithm.fail,
      );
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        return 0; // Return 0 for unique constraint error
      }
      rethrow;
    }
  }

  Future<List<Section>> getSections() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(tableSections);
    return List.generate(maps.length, (i) => Section.fromMap(maps[i]));
  }

  Future<Section?> getSectionById(int sectionId) async {
    final db = await database;
    List<Map<String, dynamic>> result = await db.query(
      tableSections,
      where: 'id = ?',
      whereArgs: [sectionId],
    );
    return result.isNotEmpty ? Section.fromMap(result.first) : null;
  }

  Future<int> updateSection(Section section) async {
    final db = await database;
    return await db.update(
      tableSections,
      section.toMap(),
      where: 'id = ?',
      whereArgs: [section.id],
    );
  }

  Future<int> deleteSection(int id) async {
    final db = await database;
    return await db.delete(tableSections, where: 'id = ?', whereArgs: [id]);
  }

  // --- Student Operations ---
  Future<void> insertStudents(List<Student> students) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var student in students) {
        await txn.insert(
          tableStudents,
          student.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<Student>> getStudentsBySection(int sectionId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableStudents,
      where: 'section_id = ?',
      whereArgs: [sectionId],
      orderBy: 'name ASC',
    );
    return List.generate(maps.length, (i) => Student.fromMap(maps[i]));
  }

  Future<List<Student>> getAllStudents() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableStudents,
      orderBy: 'name ASC',
    );
    return List.generate(maps.length, (i) => Student.fromMap(maps[i]));
  }

  Future<int> updateStudent(Student student) async {
    final db = await database;
    return await db.update(
      tableStudents,
      student.toMap(),
      where: 'id = ?',
      whereArgs: [student.id],
    );
  }

  Future<int> deleteStudent(String id) async {
    final db = await database;
    return await db.delete(tableStudents, where: 'id = ?', whereArgs: [id]);
  }

  // --- Attendance Operations ---
  Future<void> insertOrUpdateAttendance(
    List<AttendanceRecord> attendanceRecords,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var record in attendanceRecords) {
        await txn.insert(
          tableAttendance,
          record.toMap(),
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
