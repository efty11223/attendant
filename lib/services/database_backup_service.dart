import 'dart:typed_data';

import 'package:attendant/services/backup_crypto.dart';
import 'package:attendant/services/database_helper.dart';

class DatabaseBackupService {
  final DatabaseHelper _databaseHelper = DatabaseHelper.instance;

  Future<Uint8List> createEncryptedBackup(String password) async {
    final snapshot = await _databaseHelper.createDatabaseSnapshot();
    return BackupCrypto.encrypt(snapshot, password);
  }

  Future<Uint8List> decryptAndValidateBackup(
    List<int> encryptedBackup,
    String password,
  ) async {
    final databaseBytes = await BackupCrypto.decrypt(encryptedBackup, password);
    if (databaseBytes.isEmpty) {
      throw const FormatException('Backup contains no database data.');
    }
    await _databaseHelper.validateDatabaseSnapshot(databaseBytes);
    return databaseBytes;
  }

  Future<void> restoreDatabase(List<int> databaseBytes) {
    return _databaseHelper.restoreDatabaseSnapshot(databaseBytes);
  }
}
