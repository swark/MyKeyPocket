sealed class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

final class VaultNotFoundException extends AppException {
  const VaultNotFoundException() : super('No active vault exists.');
}

final class VaultOperationLockedException extends AppException {
  const VaultOperationLockedException()
      : super('The app locked during this operation. Please try again.');
}

final class InvalidVaultException extends AppException {
  const InvalidVaultException()
      : super(
          'Unable to unlock the vault. The password may be incorrect or the '
          'vault may be damaged.',
        );
}

final class UnsupportedVaultVersionException extends AppException {
  const UnsupportedVaultVersionException(this.version)
      : super('Vault format version $version is not supported.');

  final int version;
}

final class FeatureNotReadyException extends AppException {
  const FeatureNotReadyException(super.message);
}

final class MasterPasswordPolicyException extends AppException {
  const MasterPasswordPolicyException()
      : super(
            'Use a master password of at least 12 characters (up to 1024 UTF-8 bytes).');
}
