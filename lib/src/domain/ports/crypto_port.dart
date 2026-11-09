import 'dart:typed_data';

import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/password_generation_options.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';

abstract interface class CryptoPort {
  Future<VaultCreationResult> createVault({
    required String vaultId,
    required String vaultName,
    required VaultBody body,
    required String masterPassword,
  });

  Future<VaultUnlockResult> unlockWithMasterPassword({
    required EncryptedVault vault,
    required String masterPassword,
  });

  Future<VaultUnlockResult> unlockWithBiometricMaterial({
    required EncryptedVault vault,
    required Uint8List unlockMaterial,
  });

  Future<EncryptedVault> sealVault({
    required EncryptedVault currentVault,
    required VaultBody body,
    required VaultSession session,
  });

  Future<EncryptedVault> changeMasterPassword({
    required EncryptedVault currentVault,
    required VaultSession session,
    required String newMasterPassword,
  });

  /// Returns device-local material that must be placed in Keychain/Keystore.
  Future<Uint8List> exportBiometricUnlockMaterial(VaultSession session);

  Future<String> generatePassword({
    required PasswordGenerationOptions options,
  });
}
