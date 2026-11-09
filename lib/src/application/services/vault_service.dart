import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';
import 'package:my_key_pocket/src/domain/ports/biometric_port.dart';
import 'package:my_key_pocket/src/domain/ports/crypto_port.dart';
import 'package:my_key_pocket/src/domain/ports/storage_port.dart';

class VaultService {
  const VaultService({
    required CryptoPort crypto,
    required StoragePort storage,
    required BiometricPort biometric,
  })  : _crypto = crypto,
        _storage = storage,
        _biometric = biometric;

  final CryptoPort _crypto;
  final StoragePort _storage;
  final BiometricPort _biometric;

  Future<VaultUnlockResult> create({
    required String vaultId,
    required String vaultName,
    required String masterPassword,
  }) async {
    if (await _storage.activeVaultExists()) {
      throw StateError('An active vault already exists.');
    }
    if (masterPassword.isEmpty) {
      throw ArgumentError('Master password cannot be empty.');
    }

    final result = await _crypto.createVault(
      vaultId: vaultId,
      vaultName: vaultName,
      body: VaultBody.empty(),
      masterPassword: masterPassword,
    );
    try {
      await _storage.writeActiveVaultAtomically(result.encryptedVault);
      return result.unlockedVault;
    } on Object {
      result.unlockedVault.session.close();
      rethrow;
    }
  }

  Future<VaultUnlockResult> unlockWithMasterPassword(
    String masterPassword,
  ) async {
    final vault = await _requireActiveVault();
    return _crypto.unlockWithMasterPassword(
      vault: vault,
      masterPassword: masterPassword,
    );
  }

  Future<void> save({
    required VaultBody body,
    required VaultSession session,
  }) async {
    final currentVault = await _requireActiveVault();
    final encrypted = await _crypto.sealVault(
      currentVault: currentVault,
      body: body,
      session: session,
    );
    await _storage.writeActiveVaultAtomically(encrypted);
  }

  Future<void> changeMasterPassword({
    required VaultSession session,
    required String oldMasterPassword,
    required String newMasterPassword,
  }) async {
    if (newMasterPassword.isEmpty) {
      throw ArgumentError('Master password cannot be empty.');
    }

    final currentVault = await _requireActiveVault();
    final verification = await _crypto.unlockWithMasterPassword(
      vault: currentVault,
      masterPassword: oldMasterPassword,
    );
    verification.session.close();

    final backup = await _storage.createTemporaryBackup();
    if (backup == null) {
      throw StateError('Unable to create a temporary encrypted backup.');
    }

    try {
      final rewrapped = await _crypto.changeMasterPassword(
        currentVault: currentVault,
        session: session,
        newMasterPassword: newMasterPassword,
      );
      await _biometric.deleteUnlockMaterial(currentVault.vaultId);
      await _storage.writeActiveVaultAtomically(rewrapped);
      await _storage.deleteTemporaryBackup(backup);
      session.close();
    } on Object {
      await _storage.restoreTemporaryBackup(backup);
      await _storage.deleteTemporaryBackup(backup);
      rethrow;
    }
  }

  Future<EncryptedVault> _requireActiveVault() async {
    final vault = await _storage.readActiveVault();
    if (vault == null) {
      throw const VaultNotFoundException();
    }
    if (vault.format != EncryptedVault.currentFormat ||
        vault.version != EncryptedVault.currentVersion) {
      throw UnsupportedVaultVersionException(vault.version);
    }
    return vault;
  }
}
