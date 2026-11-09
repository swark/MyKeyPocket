import 'dart:io';
import 'package:my_key_pocket/src/application/services/biometric_service.dart';
import 'package:my_key_pocket/src/application/services/clipboard_service.dart';
import 'package:my_key_pocket/src/application/services/export_import_service.dart';
import 'package:my_key_pocket/src/application/services/item_service.dart';
import 'package:my_key_pocket/src/application/services/lock_service.dart';
import 'package:my_key_pocket/src/application/services/vault_service.dart';
import 'package:my_key_pocket/src/domain/ports/biometric_port.dart';
import 'package:my_key_pocket/src/domain/ports/clipboard_port.dart';
import 'package:my_key_pocket/src/domain/ports/crypto_port.dart';
import 'package:my_key_pocket/src/domain/ports/storage_port.dart';
import 'package:my_key_pocket/src/domain/ports/vault_file_port.dart';
import 'package:my_key_pocket/src/infrastructure/biometric/disabled_biometric_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/dart_crypto_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/files/platform_vault_file_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/files/system_clipboard_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/storage/local_storage_adapter.dart';

class AppDependencies {
  AppDependencies(
      {required this.crypto,
      required this.storage,
      required this.biometric,
      required this.files,
      required this.clipboard})
      : vaults = VaultService(
            crypto: crypto, storage: storage, biometric: biometric),
        biometrics = BiometricService(crypto: crypto, biometric: biometric),
        transfers = ExportImportService(
            crypto: crypto,
            storage: storage,
            biometric: biometric,
            files: files),
        clipboards = ClipboardService(clipboard: clipboard);

  static Future<AppDependencies> local(
      {Directory? directory, VaultFilePort? files}) async {
    if (directory == null) {
      final path = await PlatformVaultFileAdapter.channel
          .invokeMethod<String>('getVaultDirectory');
      if (path == null)
        throw StateError('Unable to open local encrypted storage.');
      directory = Directory(path);
    }
    return AppDependencies(
        crypto: const DartCryptoAdapter(),
        storage: LocalStorageAdapter(directory),
        biometric: const DisabledBiometricAdapter(),
        files: files ?? const PlatformVaultFileAdapter(),
        clipboard: const SystemClipboardAdapter());
  }

  final CryptoPort crypto;
  final StoragePort storage;
  final BiometricPort biometric;
  final VaultFilePort files;
  final ClipboardPort clipboard;
  final VaultService vaults;
  final BiometricService biometrics;
  final ExportImportService transfers;
  final ClipboardService clipboards;
  final ItemService items = const ItemService();
  final LockService lock = LockService();
}
