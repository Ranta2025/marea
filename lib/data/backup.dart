import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../domain/journal.dart';

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

const minPassphrase = 6;

// Argon2id with OWASP's minimum: slow to guess, bearable on a phone.
const _memory = 19456, _iterations = 2;

/// Encrypts the journal with [passphrase] (Argon2id and AES-256-GCM).
Future<String> encryptBackup(Journal journal, String passphrase) async {
  if (passphrase.length < minPassphrase) {
    throw const BackupException('Usa al menos $minPassphrase caracteres.');
  }
  return Isolate.run(() async {
    final random = Random.secure();
    final salt = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    final cipher = AesGcm.with256bits();
    final box = await cipher.encrypt(
      utf8.encode(jsonEncode(journal.toJson())),
      secretKey: await _derive(passphrase, salt),
      nonce: cipher.newNonce(),
    );
    return jsonEncode({
      'app': 'marea',
      'backup': 1,
      'salt': base64Encode(salt),
      'data': base64Encode(box.concatenation()),
    });
  });
}

/// Throws [BackupException] with a message for her when it cannot be read.
Future<Journal> decryptBackup(String source, String passphrase) =>
    Isolate.run(() async {
      final List<int> salt, data;
      try {
        final json = jsonDecode(source);
        if (json is! Map || json['app'] != 'marea' || json['backup'] != 1) {
          throw const FormatException();
        }
        salt = base64Decode(json['salt'] as String);
        data = base64Decode(json['data'] as String);
        if (salt.length != 16 || data.length < 28) {
          throw const FormatException();
        }
      } catch (_) {
        throw const BackupException('Ese archivo no es una copia de Marea.');
      }
      final List<int> clear;
      try {
        clear = await AesGcm.with256bits().decrypt(
          SecretBox.fromConcatenation(data, nonceLength: 12, macLength: 16),
          secretKey: await _derive(passphrase, salt),
        );
      } on SecretBoxAuthenticationError {
        throw const BackupException(
          'La contraseña no es correcta o el archivo está dañado.',
        );
      }
      try {
        return Journal.fromJson(jsonDecode(utf8.decode(clear)));
      } on FormatException {
        throw const BackupException(
          'La copia es de una versión más nueva. Actualiza Marea primero.',
        );
      }
    });

Future<SecretKey> _derive(String passphrase, List<int> salt) => Argon2id(
  memory: _memory,
  iterations: _iterations,
  parallelism: 1,
  hashLength: 32,
).deriveKeyFromPassword(password: passphrase, nonce: salt);
