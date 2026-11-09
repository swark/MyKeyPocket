import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart' show DartArgon2id;
import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/password_generation_options.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';
import 'package:my_key_pocket/src/domain/ports/crypto_port.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/vault_codec.dart';

final class DartCryptoAdapter implements CryptoPort {
  const DartCryptoAdapter();
  static final _cipher = AesGcm.with256bits();
  static final _random = Random.secure();

  static Uint8List _randomBytes(int length) => Uint8List.fromList(
      List<int>.generate(length, (_) => _random.nextInt(256)));

  static Future<SecretKeyData> _derive(
      String password, KdfParameters kdf) async {
    if (password.isEmpty || utf8.encode(password).length > 1024) {
      throw const InvalidVaultException();
    }
    // Do not block Flutter's UI isolate. No password or derived KEK is persisted.
    final bytes = await Isolate.run(() async {
      final input = Uint8List.fromList(utf8.encode(password));
      final state = DartArgon2id(
              parallelism: kdf.parallelism,
              memory: kdf.memoryCostKiB,
              iterations: kdf.timeCost,
              hashLength: 32,
              maxIsolates: 1)
          .newState();
      List<int>? derived;
      try {
        derived = await state.deriveKeyBytes(
            password: input, nonce: base64Decode(kdf.saltBase64));
        return Uint8List.fromList(derived);
      } finally {
        input.fillRange(0, input.length, 0);
        derived?.fillRange(0, derived.length, 0);
        state.tryReleaseMemory();
      }
    });
    try {
      return SecretKeyData(Uint8List.fromList(bytes),
          overwriteWhenDestroyed: true);
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  static KdfParameters _kdf() => KdfParameters(
      type: 'argon2id',
      version: 19,
      saltBase64: base64Encode(_randomBytes(16)),
      memoryCostKiB: 65536,
      timeCost: 3,
      parallelism: 1);

  static EncryptedVault _envelope(String id, KdfParameters kdf,
          {AeadPayload? wrappedKey, AeadPayload? payload}) =>
      EncryptedVault(
        format: EncryptedVault.currentFormat,
        version: 1,
        vaultId: id,
        vaultName: 'My Vault',
        kdf: kdf,
        wrappedKey: wrappedKey ??
            const AeadPayload(
                algorithm: VaultCodec.algorithm,
                nonceBase64: '',
                ciphertextBase64: ''),
        payload: payload ??
            const AeadPayload(
                algorithm: VaultCodec.algorithm,
                nonceBase64: '',
                ciphertextBase64: ''),
      );

  static Future<AeadPayload> _encrypt(
      List<int> bytes, SecretKey key, List<int> aad) async {
    final box = await _cipher.encrypt(bytes,
        secretKey: key, nonce: _randomBytes(12), aad: aad);
    return AeadPayload(
        algorithm: VaultCodec.algorithm,
        nonceBase64: base64Encode(box.nonce),
        ciphertextBase64: base64Encode([...box.cipherText, ...box.mac.bytes]));
  }

  static Future<Uint8List> _decrypt(
      AeadPayload payload, SecretKey key, List<int> aad) async {
    final combined = base64Decode(payload.ciphertextBase64);
    final split = combined.length - 16;
    final bytes = await _cipher.decrypt(
        SecretBox(combined.sublist(0, split),
            nonce: base64Decode(payload.nonceBase64),
            mac: Mac(combined.sublist(split))),
        secretKey: key,
        aad: aad);
    return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  }

  @override
  Future<VaultCreationResult> createVault(
      {required String vaultId,
      required String vaultName,
      required VaultBody body,
      required String masterPassword}) async {
    if (vaultName != 'My Vault')
      throw ArgumentError('Use the non-sensitive default vault name.');
    VaultCodec.validateBody(body);
    final draft = _envelope(vaultId, _kdf());
    final kek = await _derive(masterPassword, draft.kdf);
    final session = _DartVaultSession(
        vaultId, SecretKeyData(_randomBytes(32), overwriteWhenDestroyed: true));
    try {
      final wrapped =
          await _encrypt(session.key.bytes, kek, VaultCodec.wrapAad(draft));
      session.wrappedKey = wrapped.ciphertextBase64;
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(body.toJson())));
      late final AeadPayload payload;
      try {
        payload =
            await _encrypt(bytes, session.key, VaultCodec.payloadAad(draft));
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
      final vault =
          _envelope(vaultId, draft.kdf, wrappedKey: wrapped, payload: payload);
      VaultCodec.validate(vault);
      return VaultCreationResult(
          encryptedVault: vault,
          unlockedVault: VaultUnlockResult(body: body, session: session));
    } on Object {
      session.close();
      rethrow;
    } finally {
      kek.destroy();
    }
  }

  @override
  Future<VaultUnlockResult> unlockWithMasterPassword(
      {required EncryptedVault vault, required String masterPassword}) async {
    VaultCodec.validate(vault);
    SecretKeyData? kek;
    _DartVaultSession? session;
    try {
      kek = await _derive(masterPassword, vault.kdf);
      final bytes =
          await _decrypt(vault.wrappedKey, kek, VaultCodec.wrapAad(vault));
      try {
        session = _DartVaultSession(
            vault.vaultId,
            SecretKeyData(Uint8List.fromList(bytes),
                overwriteWhenDestroyed: true));
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
      return await _unlock(vault, session);
    } on Object {
      session?.close();
      throw const InvalidVaultException();
    } finally {
      kek?.destroy();
    }
  }

  static Future<VaultUnlockResult> _unlock(
      EncryptedVault vault, _DartVaultSession session) async {
    final bytes = await _decrypt(
        vault.payload, session.key, VaultCodec.payloadAad(vault));
    try {
      final body = VaultBody.fromJson(
          VaultCodec.decodeObject(bytes, VaultCodec.maxBodyBytes));
      VaultCodec.validateBody(body);
      session.wrappedKey = vault.wrappedKey.ciphertextBase64;
      return VaultUnlockResult(body: body, session: session);
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  static _DartVaultSession _require(VaultSession session, String id,
      {String? wrappedKey}) {
    if (session is! _DartVaultSession ||
        session.isClosed ||
        session.vaultId != id ||
        (wrappedKey != null && session.wrappedKey != wrappedKey)) {
      throw StateError('The vault is locked.');
    }
    return session;
  }

  @override
  Future<EncryptedVault> sealVault(
      {required EncryptedVault currentVault,
      required VaultBody body,
      required VaultSession session}) async {
    VaultCodec.validate(currentVault);
    VaultCodec.validateBody(body);
    final owned = _require(session, currentVault.vaultId,
        wrappedKey: currentVault.wrappedKey.ciphertextBase64);
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(body.toJson())));
    try {
      final payload =
          await _encrypt(bytes, owned.key, VaultCodec.payloadAad(currentVault));
      return _envelope(currentVault.vaultId, currentVault.kdf,
          wrappedKey: currentVault.wrappedKey, payload: payload);
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  @override
  Future<EncryptedVault> changeMasterPassword(
      {required EncryptedVault currentVault,
      required VaultSession session,
      required String newMasterPassword}) async {
    VaultCodec.validate(currentVault);
    final owned = _require(session, currentVault.vaultId,
        wrappedKey: currentVault.wrappedKey.ciphertextBase64);
    final unlocked = await _unlock(currentVault, owned);
    // Rotate the DEK too: previously released biometric material must not
    // decrypt a vault after its master password has changed.
    final replacement = await createVault(
        vaultId: currentVault.vaultId,
        vaultName: currentVault.vaultName,
        body: unlocked.body,
        masterPassword: newMasterPassword);
    try {
      return replacement.encryptedVault;
    } finally {
      replacement.unlockedVault.session.close();
    }
  }

  @override
  Future<Uint8List> exportBiometricUnlockMaterial(VaultSession session) async =>
      Uint8List.fromList(_require(session, session.vaultId).key.bytes);

  @override
  Future<VaultUnlockResult> unlockWithBiometricMaterial(
      {required EncryptedVault vault,
      required Uint8List unlockMaterial}) async {
    VaultCodec.validate(vault);
    if (unlockMaterial.length != 32) throw const InvalidVaultException();
    final session = _DartVaultSession(
        vault.vaultId,
        SecretKeyData(Uint8List.fromList(unlockMaterial),
            overwriteWhenDestroyed: true));
    try {
      return await _unlock(vault, session);
    } on Object {
      session.close();
      throw const InvalidVaultException();
    }
  }

  @override
  Future<String> generatePassword(
      {required PasswordGenerationOptions options}) async {
    options.validate();
    final sets = [
      if (options.includeUppercase) 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
      if (options.includeLowercase) 'abcdefghijklmnopqrstuvwxyz',
      if (options.includeNumbers) '0123456789',
      if (options.includeSymbols) r'!@#$%^&*()-_=+[]{};:,.?',
    ];
    final alphabet = sets.join();
    final chars = [for (final set in sets) set[_random.nextInt(set.length)]];
    while (chars.length < options.length) {
      chars.add(alphabet[_random.nextInt(alphabet.length)]);
    }
    chars.shuffle(_random);
    return chars.join();
  }
}

final class _DartVaultSession implements VaultSession {
  _DartVaultSession(this.vaultId, this.key);
  @override
  final String vaultId;
  final SecretKeyData key;
  String? wrappedKey;
  @override
  bool get isClosed => key.isDestroyed;
  @override
  void close() => key.destroy();
}
