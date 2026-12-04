// lib/services/database_helper.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/models/student_record_status.dart';
import 'package:attendant/models/attendance_record.dart';

enum StudentRecordUpdateResult {
  updated,
  unchanged,
  studentNotFound,
  studentIdAlreadyInUse,
}

enum StudentRecordDeletionResult {
  deleted,
  studentNotFound,
  hasEnrollments,
  hasAttendanceHistory,
}

class DatabaseHelper {
  DatabaseHelper._privateConstructor();
  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  static Database? _database;
  static const String dbName = 'attendant.db';
  static const int dbVersion = 5;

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

  Future<void> resetDatabase() async {
    String path = join(await getDatabasesPath(), dbName);
    await databaseFactory.deleteDatabase(path);
    _database = null;
    print('Database file manually deleted at $path');
  }

  Future<Database> initDb() async {
    String path = join(await getDatabasesPath(), dbName);
    return await openDatabase(
      path,
      version: dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<Uint8List> createDatabaseSnapshot() async {
    final db = await database;
    final temporaryDirectory = await getTemporaryDirectory();
    final snapshotPath = join(
      temporaryDirectory.path,
      'attendant-${DateTime.now().microsecondsSinceEpoch}.db',
    );

    try {
      await db.execute("VACUUM INTO '${snapshotPath.replaceAll("'", "''")}'");
      return await File(snapshotPath).readAsBytes();
    } finally {
      final snapshotFile = File(snapshotPath);
      if (await snapshotFile.exists()) {
        await snapshotFile.delete();
      }
    }
  }

  Future<void> validateDatabaseSnapshot(List<int> bytes) async {
    final databaseDirectory = await getDatabasesPath();
    final temporaryPath = join(
      databaseDirectory,
      'attendant-validate-${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final temporaryFile = File(temporaryPath);

    try {
      await temporaryFile.writeAsBytes(bytes, flush: true);
      await _validateDatabaseFile(temporaryPath);
    } finally {
      if (await temporaryFile.exists()) {
        await temporaryFile.delete();
      }
    }
  }

  Future<void> restoreDatabaseSnapshot(List<int> bytes) async {
    final databaseDirectory = await getDatabasesPath();
    final databasePath = join(databaseDirectory, dbName);
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final temporaryPath = join(
      databaseDirectory,
      'attendant-restore-$timestamp.db',
    );
    final rollbackPath = join(
      databaseDirectory,
      'attendant-rollback-$timestamp.db',
    );
    final temporaryFile = File(temporaryPath);
    final databaseFile = File(databasePath);
    final rollbackFile = File(rollbackPath);

    try {
      await temporaryFile.writeAsBytes(bytes, flush: true);
      await _validateDatabaseFile(temporaryPath);

      final currentDatabase = _database;
      if (currentDatabase != null) {
        await currentDatabase.close();
        _database = null;
      }

      for (final suffix in ['-wal', '-shm']) {
        final sidecar = File('$databasePath$suffix');
        if (await sidecar.exists()) {
          await sidecar.delete();
        }
      }

      final hadCurrentDatabase = await databaseFile.exists();
      if (hadCurrentDatabase) {
        await databaseFile.rename(rollbackPath);
      }

      try {
        await temporaryFile.rename(databasePath);
        _database = await initDb();
        if (hadCurrentDatabase) {
          await rollbackFile.delete();
        }
      } catch (_) {
        final openedDatabase = _database;
        if (openedDatabase != null) {
          await openedDatabase.close();
          _database = null;
        }
        if (await databaseFile.exists()) {
          await databaseFile.delete();
        }
        if (hadCurrentDatabase && await rollbackFile.exists()) {
          await rollbackFile.rename(databasePath);
          _database = await initDb();
        }
        rethrow;
      }
    } finally {
      if (await temporaryFile.exists()) {
        await temporaryFile.delete();
      }
    }
  }

  Future<void> _validateDatabaseFile(String path) async {
    Database? candidate;
    try {
      candidate = await openDatabase(
        path,
        readOnly: true,
        singleInstance: false,
        onConfigure: _onConfigure,
      );
      if (await candidate.getVersion() != dbVersion) {
        throw FormatException(
          'Backup database version is not supported. Expected version $dbVersion.',
        );
      }

      final integrityCheck = await candidate.rawQuery('PRAGMA integrity_check');
      if (integrityCheck.isEmpty || integrityCheck.first.values.first != 'ok') {
        throw const FormatException(
          'Backup database failed its integrity check.',
        );
      }

      final tables = await candidate.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final tableNames = tables
          .map((row) => row['name'])
          .whereType<String>()
          .toSet();
      const requiredTables = {
        tableSections,
        tableStudents,
        tableEnrollments,
        tableAttendance,
      };
      if (!tableNames.containsAll(requiredTables)) {
        throw const FormatException(
          'Backup database is missing required attendance data tables.',
        );
      }

      await candidate.rawQuery(
        'SELECT id, name, semester FROM $tableSections LIMIT 0',
      );
      await candidate.rawQuery('SELECT id, name FROM $tableStudents LIMIT 0');
      await candidate.rawQuery(
        'SELECT student_id, section_id, class_type FROM $tableEnrollments LIMIT 0',
      );
      await candidate.rawQuery(
        'SELECT student_id, section_id, class_type, a_date, is_present '
        'FROM $tableAttendance LIMIT 0',
      );
      if ((await candidate.rawQuery('PRAGMA foreign_key_check')).isNotEmpty) {
        throw const FormatException(
          'Backup database contains invalid attendance relationships.',
        );
      }
    } finally {
      await candidate?.close();
    }
  }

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

    // 3. Create Enrollments table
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

    // 4. Create Attendance table
    await db.execute(
      'CREATE TABLE $tableAttendance('
      'student_id TEXT NOT NULL,'
      'section_id INTEGER NOT NULL,'
      'class_type TEXT NOT NULL,'
      'a_date TEXT NOT NULL,'
      'is_present INTEGER NOT NULL,'
      'PRIMARY KEY (student_id, section_id, class_type, a_date),'
      'FOREIGN KEY (student_id) REFERENCES $tableStudents (id) ON DELETE CASCADE,'
      'FOREIGN KEY (section_id) REFERENCES $tableSections (id) ON DELETE CASCADE'
      ')',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion >= 5) return;
    if (oldVersion != 1 && oldVersion != 2) {
      throw StateError(
        'No safe database migration exists from version $oldVersion.',
      );
    }

    const legacySections = 'sections_legacy_migration';
    const legacyStudents = 'students_legacy_migration';
    const legacyAttendance = 'attendance_legacy_migration';

    await db.execute(
      'ALTER TABLE $tableAttendance RENAME TO $legacyAttendance',
    );
    await db.execute('ALTER TABLE $tableStudents RENAME TO $legacyStudents');
    await db.execute('ALTER TABLE $tableSections RENAME TO $legacySections');
    await _onCreate(db, newVersion);

    final semesterExpression = oldVersion == 1 ? "'unknown'" : 'semester';
    await db.execute('''
      INSERT INTO $tableSections (id, name, semester)
      SELECT id, name, $semesterExpression FROM $legacySections
    ''');
    await db.execute('''
      INSERT INTO $tableStudents (id, name)
      SELECT id, name FROM $legacyStudents
    ''');

    // Legacy rosters become both components; unclassified history stays in Theory.
    await db.execute('''
      INSERT INTO $tableEnrollments (student_id, section_id, class_type)
      SELECT id, section_id, 'Theory' FROM $legacyStudents
    ''');
    await db.execute('''
      INSERT INTO $tableEnrollments (student_id, section_id, class_type)
      SELECT id, section_id, 'Lab' FROM $legacyStudents
    ''');
    await db.execute('''
      INSERT INTO $tableAttendance
        (student_id, section_id, class_type, a_date, is_present)
      SELECT student_id, section_id, 'Theory', date, is_present
      FROM $legacyAttendance
    ''');

    await db.execute('DROP TABLE $legacyAttendance');
    await db.execute('DROP TABLE $legacyStudents');
    await db.execute('DROP TABLE $legacySections');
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

  /// **MODIFIED (Renamed):** Performs a FULL ROSTER REPLACE (Wipe and Insert).
  /// This function **deletes** ALL existing student enrollments for the given
  /// `sectionId` and `classType` before inserting the new list.
  /// Use this when creating a new section or when replacing the roster (e.g., CSV import).
  Future<int> bulkInsertEnrollments_Overwrite(
    List<Student> students,
    int sectionId,
    List<String> classTypes, // Accepts a list: ['Theory', 'Lab']
  ) async {
    final db = await database;
    var insertedCount = 0;

    // Use a single transaction for maximum atomicity and reliability
    await db.transaction((txn) async {
      // 1. Ensure all students exist in the global student table (Parent records)
      for (var student in students) {
        await _insertStudentIfMissing(txn, student);
      }

      // 2. Perform enrollment for each class type (Child records)
      for (final classType in classTypes) {
        // 2a. DELETE: Clears the old roster for this specific Section and Class Type
        await txn.delete(
          tableEnrollments,
          where: 'section_id = ? AND class_type = ?',
          whereArgs: [sectionId, classType],
        );

        // 2b. Insert the new enrollment records
        for (var student in students) {
          final result = await txn.insert(tableEnrollments, {
            'student_id': student.id,
            'section_id': sectionId,
            'class_type': classType,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          if (result > 0) insertedCount++;
        }
      }
    });

    return insertedCount;
  }

  /// Adds student enrollments without overwriting existing student records.
  Future<int> addStudentsToEnrollments(
    List<Student> students,
    int sectionId,
    List<String> classTypes,
  ) async {
    final db = await database;
    int insertedCount = 0;

    await db.transaction((txn) async {
      for (var student in students) {
        await _insertStudentIfMissing(txn, student);

        // 2. Attempt to enroll the student for each class type
        // (using IGNORE to prevent duplicates if student is already enrolled)
        for (final classType in classTypes) {
          final result = await txn.insert(tableEnrollments, {
            'student_id': student.id,
            'section_id': sectionId,
            'class_type': classType,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);

          // If result is > 0, an insertion occurred (it was a new enrollment)
          if (result > 0) {
            insertedCount++;
          }
        }
      }
    });

    return insertedCount;
  }

  Future<void> _insertStudentIfMissing(
    DatabaseExecutor executor,
    Student student,
  ) async {
    await executor.insert(tableStudents, {
      'id': student.id,
      'name': student.name,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<Map<String, Student>> getStudentsByIds(
    Iterable<String> studentIds,
  ) async {
    final ids = studentIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (ids.isEmpty) return {};

    final db = await database;
    final students = <String, Student>{};
    const batchSize = 900;

    for (var start = 0; start < ids.length; start += batchSize) {
      final batch = ids.skip(start).take(batchSize).toList();
      final placeholders = List.filled(batch.length, '?').join(', ');
      final rows = await db.query(
        tableStudents,
        where: 'id IN ($placeholders)',
        whereArgs: batch,
      );
      for (final row in rows) {
        final student = Student.fromMap(row);
        students[student.id] = student;
      }
    }

    return students;
  }

  Future<StudentRecordUpdateResult> updateStudentRecord({
    required String currentId,
    required Student updatedStudent,
  }) async {
    final oldId = currentId.trim();
    final newId = updatedStudent.id.trim();
    final newName = updatedStudent.name.trim();
    if (!Student.hasValidId(newId)) {
      throw ArgumentError.value(
        newId,
        'updatedStudent.id',
        'Invalid student ID',
      );
    }
    if (!Student.hasValidName(newName)) {
      throw ArgumentError.value(
        newName,
        'updatedStudent.name',
        'Invalid student name',
      );
    }

    final db = await database;
    return db.transaction((txn) async {
      final currentRows = await txn.query(
        tableStudents,
        where: 'id = ?',
        whereArgs: [oldId],
        limit: 1,
      );
      if (currentRows.isEmpty) {
        return StudentRecordUpdateResult.studentNotFound;
      }

      final currentStudent = Student.fromMap(currentRows.first);
      if (currentStudent.id == newId && currentStudent.name == newName) {
        return StudentRecordUpdateResult.unchanged;
      }

      if (currentStudent.id == newId) {
        await txn.update(
          tableStudents,
          {'name': newName},
          where: 'id = ?',
          whereArgs: [oldId],
        );
        return StudentRecordUpdateResult.updated;
      }

      final conflictingStudents = await txn.query(
        tableStudents,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [newId],
        limit: 1,
      );
      if (conflictingStudents.isNotEmpty) {
        return StudentRecordUpdateResult.studentIdAlreadyInUse;
      }

      await txn.insert(tableStudents, {'id': newId, 'name': newName});
      await txn.update(
        tableEnrollments,
        {'student_id': newId},
        where: 'student_id = ?',
        whereArgs: [oldId],
      );
      await txn.update(
        tableAttendance,
        {'student_id': newId},
        where: 'student_id = ?',
        whereArgs: [oldId],
      );
      await txn.delete(tableStudents, where: 'id = ?', whereArgs: [oldId]);

      return StudentRecordUpdateResult.updated;
    });
  }

  Future<int> deleteEnrollment(
    int sectionId,
    String classType,
    String studentId,
  ) async {
    final db = await database;
    return await db.delete(
      tableEnrollments,
      where: 'section_id = ? AND class_type = ? AND student_id = ?',
      whereArgs: [sectionId, classType, studentId],
    );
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

  Future<Map<String, StudentRecordStatus>> getStudentRecordStatuses() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT s.id,
        COALESCE(enrollment_counts.total_count, 0) AS enrollment_count,
        COALESCE(attendance_counts.total_count, 0) AS attendance_count
      FROM $tableStudents s
      LEFT JOIN (
        SELECT student_id, COUNT(*) AS total_count
        FROM $tableEnrollments
        GROUP BY student_id
      ) enrollment_counts ON enrollment_counts.student_id = s.id
      LEFT JOIN (
        SELECT student_id, COUNT(*) AS total_count
        FROM $tableAttendance
        GROUP BY student_id
      ) attendance_counts ON attendance_counts.student_id = s.id
    ''');

    return {
      for (final row in rows)
        row['id'] as String: StudentRecordStatus(
          enrollmentCount: row['enrollment_count'] as int,
          attendanceCount: row['attendance_count'] as int,
        ),
    };
  }

  Future<StudentRecordDeletionResult> deleteStudentRecordIfUnused(
    String studentId,
  ) async {
    final db = await database;
    return db.transaction((txn) async {
      final studentRows = await txn.query(
        tableStudents,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [studentId],
        limit: 1,
      );
      if (studentRows.isEmpty) {
        return StudentRecordDeletionResult.studentNotFound;
      }

      final enrollmentRows = await txn.query(
        tableEnrollments,
        columns: ['student_id'],
        where: 'student_id = ?',
        whereArgs: [studentId],
        limit: 1,
      );
      if (enrollmentRows.isNotEmpty) {
        return StudentRecordDeletionResult.hasEnrollments;
      }

      final attendanceRows = await txn.query(
        tableAttendance,
        columns: ['student_id'],
        where: 'student_id = ?',
        whereArgs: [studentId],
        limit: 1,
      );
      if (attendanceRows.isNotEmpty) {
        return StudentRecordDeletionResult.hasAttendanceHistory;
      }

      await txn.delete(tableStudents, where: 'id = ?', whereArgs: [studentId]);
      return StudentRecordDeletionResult.deleted;
    });
  }

  // -------------------------------------------------------------------
  // --- Attendance Operations ---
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

  // 🎯 NEW: Method to get attendance summary (total classes, present count, percentage) for an entire section
  Future<List<Map<String, dynamic>>> getSectionAttendanceSummary(
    int sectionId,
    String classType,
  ) async {
    final db = await database;

    return await db.rawQuery(
      '''
      SELECT 
        S.id AS student_id, 
        S.name AS student_name,
        COUNT(A.a_date) AS total_classes,
        SUM(CASE WHEN A.is_present = 1 THEN 1 ELSE 0 END) AS present_count,
        CAST(SUM(CASE WHEN A.is_present = 1 THEN 1 ELSE 0 END) AS REAL) * 100 / 
          NULLIF(COUNT(A.a_date), 0) AS percentage
      FROM $tableStudents S
      INNER JOIN $tableEnrollments E 
        ON S.id = E.student_id
      LEFT JOIN $tableAttendance A 
        ON S.id = A.student_id 
        AND E.section_id = A.section_id
        AND E.class_type = A.class_type
      WHERE E.section_id = ? AND E.class_type = ?
      GROUP BY S.id, S.name
      ORDER BY S.name ASC
      ''',
      [sectionId, classType],
    );
  }
}
