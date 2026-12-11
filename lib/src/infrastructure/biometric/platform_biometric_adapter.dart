import 'dart:typed_data';

import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/ports/biometric_port.dart';

final class PlatformBiometricAdapter implements BiometricPort {
  const PlatformBiometricAdapter();

  static const _notReady = FeatureNotReadyException(
    'Platform biometric storage has not been implemented yet.',
  );

  @override
  Future<void> deleteUnlockMaterial(String vaultId) async {
    throw _notReady;
  }

  @override
  Future<bool> isAvailable() async => throw _notReady;

  @override
  Future<Uint8List?> readUnlockMaterial({
    required String vaultId,
    required String localizedReason,
  }) async {
    throw _notReady;
  }

  @override
  Future<void> saveUnlockMaterial({
    required String vaultId,
    required Uint8List material,
  }) async {
    throw _notReady;
  }
}
