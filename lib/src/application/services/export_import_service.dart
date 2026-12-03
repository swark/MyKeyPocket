import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';
import 'package:my_key_pocket/src/domain/ports/biometric_port.dart';
import 'package:my_key_pocket/src/domain/ports/crypto_port.dart';
import 'package:my_key_pocket/src/domain/ports/storage_port.dart';
import 'package:my_key_pocket/src/domain/ports/vault_file_port.dart';

class ExportImportService {
  const ExportImportService(
      {required CryptoPort crypto,
      required StoragePort storage,
      required BiometricPort biometric,
      required VaultFilePort files})
      : _crypto = crypto,
        _storage = storage,
        _biometric = biometric,
        _files = files;

  final CryptoPort _crypto;
  final StoragePort _storage;
  final BiometricPort _biometric;
  final VaultFilePort _files;

  Future<bool> export(
      {required String masterPassword,
      required DateTime now,
      void Function()? checkAuthorization}) async {
    final vault = await _storage.readActiveVault();
    if (vault == null) throw const VaultNotFoundException();
    // Authenticate the exact snapshot being exported, never a UI-supplied bool.
    await _verifyExportSnapshot(vault, masterPassword);
    checkAuthorization?.call();
    final date = now.toLocal();
    final name = 'mykeypocket-' +
        date.year.toString().padLeft(4, '0') +
        date.month.toString().padLeft(2, '0') +
        date.day.toString().padLeft(2, '0') +
        '.mkpvault';
    return _files.exportVault(vault: vault, suggestedFileName: name);
  }

  Future<void> _verifyExportSnapshot(
      EncryptedVault vault, String password) async {
    final verified = await _crypto.unlockWithMasterPassword(
        vault: vault, masterPassword: password);
    verified.session.close();
    // The extra decrypted body stays in this short-lived verification frame,
    // not in the frame awaiting the external provider's picker.
  }

  Future<EncryptedVault?> pickImport() => _files.importVault();

  Future<VaultUnlockResult> import(
      {required EncryptedVault candidate,
      required String masterPassword,
      void Function()? checkAuthorization}) async {
    if (candidate.version != 1)
      throw UnsupportedVaultVersionException(candidate.version);
    final unlocked = await _crypto.unlockWithMasterPassword(
        vault: candidate, masterPassword: masterPassword);
    TemporaryBackupToken? backup;
    try {
      final current = await _storage.readActiveVault();
      checkAuthorization?.call();
      if (current != null) {
        backup = await _storage.createTemporaryBackup();
        if (backup == null)
          throw StateError('Unable to create an encrypted rollback file.');
        await _biometric.deleteUnlockMaterial(current.vaultId);
      }
      checkAuthorization?.call();
      await _storage.writeActiveVaultAtomically(candidate);
      if (backup != null) await _storage.deleteTemporaryBackup(backup);
      return unlocked;
    } on Object {
      unlocked.session.close();
      if (backup != null) {
        await _storage.restoreTemporaryBackup(backup);
        await _storage.deleteTemporaryBackup(backup);
      }
      rethrow;
    }
  }
}
