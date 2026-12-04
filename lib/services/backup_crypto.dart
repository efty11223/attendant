import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class BackupCrypto {
  static const _format = 'attendant-database-backup';
  static const _version = 1;
  static const _iterations = 600000;
  static const _saltLength = 16;
  static const minimumPasswordLength = 8;
  static const _aad = 'attendant-database-backup:v1';

  static final _cipher = AesGcm.with256bits();
  static final _keyDerivation = Pbkdf2.hmacSha256(
    iterations: _iterations,
    bits: 256,
  );

  static Future<Uint8List> encrypt(List<int> clearData, String password) async {
    if (password.length < minimumPasswordLength) {
      throw ArgumentError(
        'Backup passwords must be at least $minimumPasswordLength characters.',
      );
    }

    final random = Random.secure();
    final salt = List<int>.generate(_saltLength, (_) => random.nextInt(256));
    final secretKey = await _keyDerivation.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    final secretBox = await _cipher.encrypt(
      clearData,
      secretKey: secretKey,
      aad: utf8.encode(_aad),
    );

    final envelope = {
      'format': _format,
      'version': _version,
      'salt': base64Encode(salt),
      'nonce': base64Encode(secretBox.nonce),
      'ciphertext': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
  }

  static Future<Uint8List> decrypt(
    List<int> encryptedData,
    String password,
  ) async {
    final decoded = jsonDecode(utf8.decode(encryptedData));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != _format ||
        decoded['version'] != _version) {
      throw const FormatException('Unsupported or invalid backup file.');
    }

    final salt = _decodeField(decoded, 'salt');
    final nonce = _decodeField(decoded, 'nonce');
    final ciphertext = _decodeField(decoded, 'ciphertext');
    final mac = _decodeField(decoded, 'mac');
    if (salt.length != _saltLength ||
        nonce.length != _cipher.nonceLength ||
        mac.length != _cipher.macAlgorithm.macLength) {
      throw const FormatException('Backup file has invalid encryption data.');
    }

    final secretKey = await _keyDerivation.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    try {
      final clearData = await _cipher.decrypt(
        SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
        secretKey: secretKey,
        aad: utf8.encode(_aad),
      );
      return Uint8List.fromList(clearData);
    } on SecretBoxAuthenticationError {
      throw const FormatException(
        'Incorrect password or the backup file is damaged.',
      );
    }
  }

  static List<int> _decodeField(Map<String, dynamic> envelope, String field) {
    final value = envelope[field];
    if (value is! String) {
      throw FormatException('Backup file is missing "$field".');
    }
    try {
      return base64Decode(value);
    } on FormatException {
      throw FormatException('Backup file has invalid "$field" data.');
    }
  }
}
