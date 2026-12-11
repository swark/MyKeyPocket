import 'dart:typed_data';

import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';
import 'package:my_key_pocket/src/domain/ports/biometric_port.dart';
import 'package:my_key_pocket/src/domain/ports/crypto_port.dart';

class BiometricService {
  const BiometricService({
    required CryptoPort crypto,
    required BiometricPort biometric,
  })  : _crypto = crypto,
        _biometric = biometric;

  final CryptoPort _crypto;
  final BiometricPort _biometric;

  Future<void> enable(VaultSession session) async {
    if (!await _biometric.isAvailable()) {
      throw const FeatureNotReadyException(
        'Biometric authentication is unavailable on this device.',
      );
    }

    final material = await _crypto.exportBiometricUnlockMaterial(session);
    try {
      await _biometric.saveUnlockMaterial(
        vaultId: session.vaultId,
        material: material,
      );
    } finally {
      _wipe(material);
    }
  }

  Future<VaultUnlockResult> unlock(EncryptedVault vault) async {
    final material = await _biometric.readUnlockMaterial(
      vaultId: vault.vaultId,
      localizedReason: 'Unlock MyKeyPocket',
    );
    if (material == null) {
      throw const InvalidVaultException();
    }

    try {
      return await _crypto.unlockWithBiometricMaterial(
        vault: vault,
        unlockMaterial: material,
      );
    } finally {
      _wipe(material);
    }
  }

  Future<void> disable(String vaultId) {
    return _biometric.deleteUnlockMaterial(vaultId);
  }

  void _wipe(Uint8List bytes) => bytes.fillRange(0, bytes.length, 0);
}
