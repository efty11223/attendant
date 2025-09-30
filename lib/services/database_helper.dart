// lib/services/database_helper.dart
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/models/attendance_record.dart';

class DatabaseHelper {
  static Database? _database;
  // Reverting to original name but keeping a high version to ensure upgrade attempts are correct
  static const String dbName = 'attendant.db';
  static const int dbVersion = 5; // Incrementing version again for safety

  // Table names
  static const String tableSections = 'sections';
  static const String tableStudents = 'students';
  static const String tableEnrollments = 'enrollments';
  static const String tableAttendance = 'attendance';

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await initDb();
    return _database!;
  }

  // New method for manual database deletion (for debugging/reset)
  Future<void> resetDatabase() async {
    String path = join(await getDatabasesPath(), dbName);
    await databaseFactory.deleteDatabase(path);
    _database = null; // Clear the in-memory reference
    print('Database file manually deleted at $path');
  }

  Future<Database> initDb() async {
    String path = join(await getDatabasesPath(), dbName);

    // Use factory to open the database with the recommended transaction settings
    return await openDatabase(
      path,
      version: dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // Explicitly enable foreign key constraints immediately
  Future _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Create Sections table
    await db.execute('''
      CREATE TABLE $tableSections(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        semester TEXT NOT NULL,
        UNIQUE(name, semester)
      )
    ''');

    // 2. Create Students table
    await db.execute('''
      CREATE TABLE $tableStudents(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL
      )
    ''');

    // 3. Create Enrollments table (NEW linking table with class_type)
    await db.execute('''
      CREATE TABLE $tableEnrollments(
        student_id TEXT NOT NULL,
        section_id INTEGER NOT NULL,
        class_type TEXT NOT NULL,
        PRIMARY KEY (student_id, section_id, class_type),
        FOREIGN KEY (student_id) REFERENCES $tableStudents (id) ON DELETE CASCADE,
        FOREIGN KEY (section_id) REFERENCES $tableSections (id) ON DELETE CASCADE
      )
    ''');

    // 4. Create Attendance table (ADDED class_type)
    await db.execute(
      'CREATE TABLE $tableAttendance('
      'student_id TEXT NOT NULL,'
      'section_id INTEGER NOT NULL,'
      'class_type TEXT NOT NULL,'
      'a_date TEXT NOT NULL,' // <-- Using the simple name
      'is_present INTEGER NOT NULL,'
      'PRIMARY KEY (student_id, section_id, class_type, a_date),' // <-- Simple key
      'FOREIGN KEY (student_id) REFERENCES $tableStudents (id) ON DELETE CASCADE,'
      'FOREIGN KEY (section_id) REFERENCES $tableSections (id) ON DELETE CASCADE'
      ')',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // For large schema changes (V3 to V5), the safest option is dropping and recreating tables.
    // WARNING: This will delete all user data if you didn't manually handle migration.
    if (oldVersion < 5) {
      await db.execute('DROP TABLE IF EXISTS $tableAttendance');
      await db.execute('DROP TABLE IF EXISTS $tableEnrollments');
      await db.execute('DROP TABLE IF EXISTS $tableStudents');
      await db.execute('DROP TABLE IF EXISTS $tableSections');
      await _onCreate(db, newVersion);
    }
  }

  // -------------------------------------------------------------------
  // --- Section Operations ---
  // -------------------------------------------------------------------

  Future<int?> insertSection(Section section) async {
    final db = await database;
    try {
      return await db.insert(
        tableSections,
        section.toMap(),
        conflictAlgorithm: ConflictAlgorithm.fail,
      );
    } on DatabaseException catch (e) {
      if (e.toString().contains('UNIQUE constraint failed')) {
        return 0;
      }
      rethrow;
    }
  }

  Future<List<Section>> getSections() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(tableSections);
    return List.generate(maps.length, (i) => Section.fromMap(maps[i]));
  }

  Future<int> deleteSection(int id) async {
    final db = await database;
    return await db.delete(tableSections, where: 'id = ?', whereArgs: [id]);
  }

  // -------------------------------------------------------------------
  // --- Student & Enrollment Operations ---
  // -------------------------------------------------------------------

  Future<void> insertStudents(List<Student> students) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var student in students) {
        await txn.insert(tableStudents, {
          'id': student.id,
          'name': student.name,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<void> enrollStudent(
    String studentId,
    int sectionId,
    String classType,
  ) async {
    final db = await database;
    await db.insert(tableEnrollments, {
      'student_id': studentId,
      'section_id': sectionId,
      'class_type': classType,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> insertEnrollments(
    List<Student> students,
    int sectionId,
    String classType,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var student in students) {
        // 1. Ensure the student exists
        await txn.insert(tableStudents, {
          'id': student.id,
          'name': student.name,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);

        // 2. Insert the enrollment record
        await txn.insert(tableEnrollments, {
          'student_id': student.id,
          'section_id': sectionId,
          'class_type': classType,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<List<Student>> getStudentsBySectionAndClass(
    int sectionId,
    String classType,
  ) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT s.id, s.name, e.section_id as section_id
      FROM $tableStudents s
      INNER JOIN $tableEnrollments e
      ON s.id = e.student_id
      WHERE e.section_id = ? AND e.class_type = ?
      ORDER BY s.name ASC
    ''',
      [sectionId, classType],
    );
    return List.generate(maps.length, (i) => Student.fromMap(maps[i]));
  }

  Future<List<Student>> getStudentsBySection(int sectionId) async {
    return getStudentsBySectionAndClass(sectionId, 'Theory');
  }

  Future<List<Student>> getAllStudents() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableStudents,
      orderBy: 'name ASC',
    );
    return List.generate(maps.length, (i) => Student.fromMap(maps[i]));
  }

  // -------------------------------------------------------------------
  // --- Attendance Operations (Modified to include classType) ---
  // -------------------------------------------------------------------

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

  Future<List<Map<String, dynamic>>> getAttendanceForDateAndClass(
    int sectionId,
    String classType,
    String date,
  ) async {
    final db = await database;

    return await db.rawQuery(
      '''
      SELECT s.id as student_id, s.name as student_name, a.is_present
      FROM $tableStudents s
      INNER JOIN $tableEnrollments e ON s.id = e.student_id
      LEFT JOIN $tableAttendance a ON 
          s.id = a.student_id AND 
          e.section_id = a.section_id AND 
          e.class_type = a.class_type AND 
          a.a_date = ?
      WHERE e.section_id = ? AND e.class_type = ?
      ORDER BY s.name ASC
    ''',
      [date, sectionId, classType],
    );
  }

  Future<List<Map<String, dynamic>>> getAttendanceForDate(
    int sectionId,
    String date,
  ) async {
    return getAttendanceForDateAndClass(sectionId, 'Theory', date);
  }

  Future<List<Map<String, dynamic>>> getStudentAttendanceHistoryByClass(
    String studentId,
    int sectionId,
    String classType,
  ) async {
    final db = await database;
    return await db.query(
      tableAttendance,
      where: 'student_id = ? AND section_id = ? AND class_type = ?',
      whereArgs: [studentId, sectionId, classType],
      orderBy: 'a_date DESC',
    );
  }
}
