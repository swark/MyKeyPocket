import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';

class TemporaryBackupToken {
  const TemporaryBackupToken(this.value);

  final String value;
}

abstract interface class StoragePort {
  Future<bool> activeVaultExists();

  Future<EncryptedVault?> readActiveVault();

  /// Replaces the active vault without exposing a partially written file.
  Future<void> writeActiveVaultAtomically(EncryptedVault vault);

  Future<TemporaryBackupToken?> createTemporaryBackup();

  Future<void> restoreTemporaryBackup(TemporaryBackupToken token);

  Future<void> deleteTemporaryBackup(TemporaryBackupToken token);
}
