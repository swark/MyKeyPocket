import 'dart:typed_data';
import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/ports/biometric_port.dart';

/// This POC never enrolls biometrics or stores any biometric unlock material.
final class DisabledBiometricAdapter implements BiometricPort {
  const DisabledBiometricAdapter();
  @override
  Future<bool> isAvailable() async => false;
  @override
  Future<void> deleteUnlockMaterial(String vaultId) async {}
  @override
  Future<Uint8List?> readUnlockMaterial(
          {required String vaultId, required String localizedReason}) async =>
      throw const FeatureNotReadyException(
          'Biometric unlock is not enabled in this POC.');
  @override
  Future<void> saveUnlockMaterial(
          {required String vaultId, required Uint8List material}) async =>
      throw const FeatureNotReadyException(
          'Biometric unlock is not enabled in this POC.');
}
