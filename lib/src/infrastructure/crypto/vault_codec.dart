import 'dart:convert';
import 'dart:typed_data';

import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';

/// Versioned wire format. Apply cheap limits before decoding or running KDFs.
abstract final class VaultCodec {
  static const maxFileBytes = 16 * 1024 * 1024;
  static const maxBodyBytes = 8 * 1024 * 1024;
  static const algorithm = 'aes-256-gcm';

  static Uint8List encode(EncryptedVault vault) {
    validate(vault);
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(vault.toJson())));
    if (bytes.length > maxFileBytes) throw const InvalidVaultException();
    return bytes;
  }

  static EncryptedVault decode(List<int> bytes) {
    try {
      final json = decodeObject(bytes, maxFileBytes);
      if (json['format'] != EncryptedVault.currentFormat)
        throw const InvalidVaultException();
      if (json['version'] is int && json['version'] != 1) {
        throw UnsupportedVaultVersionException(json['version']! as int);
      }
      _keys(json, {
        'format',
        'version',
        'vaultId',
        'vaultName',
        'kdf',
        'wrappedKey',
        'payload'
      });
      _keys(json['kdf']! as Map<String, Object?>, {
        'type',
        'version',
        'salt',
        'memoryCostKiB',
        'timeCost',
        'parallelism'
      });
      for (final name in ['wrappedKey', 'payload']) {
        _keys(json[name]! as Map<String, Object?>,
            {'algorithm', 'nonce', 'ciphertext'});
      }
      final vault = EncryptedVault.fromJson(json);
      validate(vault);
      return vault;
    } on UnsupportedVaultVersionException {
      rethrow;
    } on Object {
      throw const InvalidVaultException();
    }
  }

  static void validate(EncryptedVault vault) {
    if (vault.version != 1)
      throw UnsupportedVaultVersionException(vault.version);
    if (vault.format != EncryptedVault.currentFormat ||
        !RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
            .hasMatch(vault.vaultId) ||
        vault.vaultName != 'My Vault' ||
        vault.kdf.type != 'argon2id' ||
        vault.kdf.version != 19 ||
        vault.kdf.memoryCostKiB != 65536 ||
        vault.kdf.timeCost != 3 ||
        vault.kdf.parallelism != 1) {
      throw const InvalidVaultException();
    }
    _base64(vault.kdf.saltBase64, length: 16);
    for (final box in [vault.wrappedKey, vault.payload]) {
      if (box.algorithm != algorithm) throw const InvalidVaultException();
      _base64(box.nonceBase64, length: 12);
      final ciphertext = _base64(box.ciphertextBase64);
      if (ciphertext.length < 16 || ciphertext.length > maxBodyBytes + 16)
        throw const InvalidVaultException();
    }
    _base64(vault.wrappedKey.ciphertextBase64, length: 48);
  }

  static void validateBody(VaultBody body) {
    if (body.items.length > 10000) throw const InvalidVaultException();
    final ids = <String>{};
    for (final item in body.items) {
      if (item.id.isEmpty ||
          item.id.length > 128 ||
          !ids.add(item.id) ||
          item.title.isEmpty ||
          item.title.length > 1024 ||
          item.username.length > 4096 ||
          item.password.length > 4096 ||
          item.url.length > 8192 ||
          item.notes.length > 65536 ||
          item.tags.length > 100 ||
          item.tags.any((tag) => tag.length > 256) ||
          item.updatedAt.isBefore(item.createdAt))
        throw const InvalidVaultException();
    }
  }

  static Uint8List encodeBody(VaultBody body) {
    final bytes = utf8.encode(jsonEncode(body.toJson()));
    if (bytes.length > maxBodyBytes) {
      bytes.fillRange(0, bytes.length, 0);
      throw const InvalidVaultException();
    }
    return bytes;
  }

  /// Fixed-order ASCII JSON arrays: see docs/vault-format-v1.md.
  static List<int> wrapAad(EncryptedVault v) => utf8.encode(jsonEncode([
        'mkp-wrap-v1',
        v.format,
        v.version,
        v.vaultId,
        v.vaultName,
        v.kdf.type,
        v.kdf.version,
        v.kdf.saltBase64,
        v.kdf.memoryCostKiB,
        v.kdf.timeCost,
        v.kdf.parallelism,
        v.wrappedKey.algorithm,
      ]));

  /// Independent of the KEK to permit DEK rewrapping.
  static List<int> payloadAad(EncryptedVault v) => utf8.encode(jsonEncode([
        'mkp-payload-v1',
        v.format,
        v.version,
        v.vaultId,
        v.vaultName,
        v.payload.algorithm,
      ]));

  static Map<String, Object?> decodeObject(List<int> bytes, int limit) {
    if (bytes.length > limit) throw const InvalidVaultException();
    final text = utf8.decode(bytes);
    var depth = 0;
    var quoted = false;
    var escaped = false;
    for (final rune in text.codeUnits) {
      if (quoted) {
        if (escaped) {
          escaped = false;
        } else if (rune == 92) {
          escaped = true;
        } else if (rune == 34) {
          quoted = false;
        }
      } else if (rune == 34) {
        quoted = true;
      } else if (rune == 123 || rune == 91) {
        if (++depth > 12) throw const InvalidVaultException();
      } else if (rune == 125 || rune == 93) {
        depth--;
      }
    }
    return jsonDecode(text) as Map<String, Object?>;
  }

  static Uint8List _base64(String value, {int? length}) {
    if (value.length > (maxBodyBytes + 16) * 4 ~/ 3 + 8)
      throw const InvalidVaultException();
    final bytes = base64Decode(value);
    if (base64Encode(bytes) != value ||
        (length != null && bytes.length != length))
      throw const InvalidVaultException();
    return bytes;
  }

  static void _keys(Map<String, Object?> value, Set<String> expected) {
    if (value.length != expected.length || !value.keys.every(expected.contains))
      throw const InvalidVaultException();
  }
}
