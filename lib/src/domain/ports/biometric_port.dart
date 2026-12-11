import 'dart:typed_data';

abstract interface class BiometricPort {
  Future<bool> isAvailable();

  /// Stores material behind device authentication and hardware-backed storage
  /// where the platform supports it.
  Future<void> saveUnlockMaterial({
    required String vaultId,
    required Uint8List material,
  });

  /// Triggers platform authentication before returning the protected material.
  Future<Uint8List?> readUnlockMaterial({
    required String vaultId,
    required String localizedReason,
  });

  Future<void> deleteUnlockMaterial(String vaultId);
}
