import 'dart:convert';
import 'dart:typed_data';

import 'package:attendant/services/backup_crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('encrypts backup data and rejects an incorrect password', () async {
    final clearData = Uint8List.fromList([0, 1, 2, 3, 255]);
    final encrypted = await BackupCrypto.encrypt(
      clearData,
      'correct-horse-battery',
    );

    expect(utf8.decode(encrypted), isNot(contains('correct-horse-battery')));
    expect(
      await BackupCrypto.decrypt(encrypted, 'correct-horse-battery'),
      clearData,
    );
    await expectLater(
      BackupCrypto.decrypt(encrypted, 'incorrect-password'),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects unsupported backup files', () async {
    await expectLater(
      BackupCrypto.decrypt(Uint8List.fromList(utf8.encode('{}')), 'password'),
      throwsA(isA<FormatException>()),
    );
  });
}
