import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/password_generation_options.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/dart_crypto_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/vault_codec.dart';

void main() {
  const crypto = DartCryptoAdapter();
  const password = 'a long POC master passphrase';
  const id = '00112233-4455-4677-8899-aabbccddeeff';
  late VaultCreationResult creation;
  late VaultBody body;

  setUpAll(() async {
    body = VaultBody(items: [
      VaultItem(
          id: 'one',
          type: VaultItemType.login,
          title: 'Private service',
          username: 'alice@example.test',
          password: 's3cret-value!',
          url: 'https://example.test',
          notes: 'private note',
          tags: const ['private'],
          createdAt: DateTime.utc(2026, 10, 30),
          updatedAt: DateTime.utc(2026, 10, 30))
    ]);
    creation = await crypto.createVault(
        vaultId: id,
        vaultName: 'My Vault',
        body: body,
        masterPassword: password);
  });
  tearDownAll(() => creation.unlockedVault.session.close());

  test('real Argon2id and AES-GCM round trip; file has no item plaintext',
      () async {
    final bytes = VaultCodec.encode(creation.encryptedVault);
    final text = utf8.decode(bytes);
    for (final secret in [
      'Private service',
      'alice@example.test',
      's3cret-value!',
      password
    ]) {
      expect(text, isNot(contains(secret)));
    }
    final result = await crypto.unlockWithMasterPassword(
        vault: VaultCodec.decode(bytes), masterPassword: password);
    expect(result.body.toJson(), body.toJson());
    result.session.close();
  });

  test('wrong password returns the generic authentication error', () async {
    await expectLater(
        crypto.unlockWithMasterPassword(
            vault: creation.encryptedVault, masterPassword: 'wrong password'),
        throwsA(isA<InvalidVaultException>()));
  });

  test('modified ciphertext and identity cannot release plaintext', () async {
    final material = await crypto
        .exportBiometricUnlockMaterial(creation.unlockedVault.session);
    try {
      final json = creation.encryptedVault.toJson();
      final payload =
          Map<String, Object?>.from(json['payload']! as Map<String, Object?>);
      final bytes = base64Decode(payload['ciphertext']! as String);
      bytes[0] ^= 1;
      payload['ciphertext'] = base64Encode(bytes);
      json['payload'] = payload;
      await expectLater(
          crypto.unlockWithBiometricMaterial(
              vault: EncryptedVault.fromJson(json), unlockMaterial: material),
          throwsA(isA<InvalidVaultException>()));
      final identityTamper = creation.encryptedVault.toJson()
        ..['vaultId'] = '10112233-4455-4677-8899-aabbccddeeff';
      await expectLater(
          crypto.unlockWithBiometricMaterial(
              vault: EncryptedVault.fromJson(identityTamper),
              unlockMaterial: material),
          throwsA(isA<InvalidVaultException>()));
    } finally {
      material.fillRange(0, material.length, 0);
    }
  });

  test('each save has a new nonce and closed sessions cannot save', () async {
    final updated = await crypto.sealVault(
        currentVault: creation.encryptedVault,
        body: body,
        session: creation.unlockedVault.session);
    expect(updated.payload.nonceBase64,
        isNot(creation.encryptedVault.payload.nonceBase64));
    final result = await crypto.unlockWithMasterPassword(
        vault: updated, masterPassword: password);
    result.session.close();
    await expectLater(
        crypto.sealVault(
            currentVault: updated, body: body, session: result.session),
        throwsStateError);
  });

  test(
      'changing password rotates the DEK and rejects old password and material',
      () async {
    final changed = await crypto.changeMasterPassword(
        currentVault: creation.encryptedVault,
        session: creation.unlockedVault.session,
        newMasterPassword: 'new long master passphrase');
    expect(changed.payload.toJson(),
        isNot(creation.encryptedVault.payload.toJson()));
    final oldMaterial = await crypto
        .exportBiometricUnlockMaterial(creation.unlockedVault.session);
    try {
      await expectLater(
          crypto.unlockWithBiometricMaterial(
              vault: changed, unlockMaterial: oldMaterial),
          throwsA(isA<InvalidVaultException>()));
      await expectLater(
          crypto.sealVault(
              currentVault: changed,
              body: body,
              session: creation.unlockedVault.session),
          throwsStateError);
    } finally {
      oldMaterial.fillRange(0, oldMaterial.length, 0);
    }
    expect(
        changed.kdf.saltBase64, isNot(creation.encryptedVault.kdf.saltBase64));
    await expectLater(
        crypto.unlockWithMasterPassword(
            vault: changed, masterPassword: password),
        throwsA(isA<InvalidVaultException>()));
    final result = await crypto.unlockWithMasterPassword(
        vault: changed, masterPassword: 'new long master passphrase');
    expect(result.body.toJson(), body.toJson());
    result.session.close();
  });

  test('rejects excessive KDF parameters before allocating KDF memory', () {
    final json = creation.encryptedVault.toJson();
    final kdf = Map<String, Object?>.from(json['kdf']! as Map<String, Object?>)
      ..['memoryCostKiB'] = 1 << 30;
    json['kdf'] = kdf;
    expect(() => VaultCodec.decode(utf8.encode(jsonEncode(json))),
        throwsA(isA<InvalidVaultException>()));
    expect(() => VaultCodec.decode(utf8.encode('[' * 20)),
        throwsA(isA<InvalidVaultException>()));
  });

  test('secure generator includes each selected character class', () async {
    final generated = await crypto.generatePassword(
        options: const PasswordGenerationOptions());
    expect(generated.length, 20);
    for (final pattern in [r'[A-Z]', r'[a-z]', r'[0-9]', r'[^a-zA-Z0-9]']) {
      expect(RegExp(pattern).hasMatch(generated), isTrue);
    }
  });

  test('decrypts an independently generated Python Argon2/AES-GCM vector',
      () async {
    final fixture = jsonDecode(
            await File('test/fixtures/vault-v1-python.json').readAsString())
        as Map<String, Object?>;
    final vault = VaultCodec.decode(utf8.encode(jsonEncode(fixture['vault'])));
    final result = await crypto.unlockWithMasterPassword(
        vault: vault, masterPassword: fixture['masterPassword']! as String);
    expect(result.body.toJson(), fixture['body']);
    result.session.close();
  });
}
