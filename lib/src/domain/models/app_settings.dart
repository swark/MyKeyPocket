import 'package:my_key_pocket/src/core/security_defaults.dart';

class AppSettings {
  const AppSettings({
    this.autoLockDelay = SecurityDefaults.autoLockDelay,
    this.clipboardClearDelay = SecurityDefaults.clipboardClearDelay,
    this.biometricUnlockEnabled = false,
  });

  final Duration autoLockDelay;
  final Duration clipboardClearDelay;
  final bool biometricUnlockEnabled;

  AppSettings copyWith({
    Duration? autoLockDelay,
    Duration? clipboardClearDelay,
    bool? biometricUnlockEnabled,
  }) {
    return AppSettings(
      autoLockDelay: autoLockDelay ?? this.autoLockDelay,
      clipboardClearDelay: clipboardClearDelay ?? this.clipboardClearDelay,
      biometricUnlockEnabled:
          biometricUnlockEnabled ?? this.biometricUnlockEnabled,
    );
  }
}
