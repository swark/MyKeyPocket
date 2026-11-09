import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_key_pocket/src/app/app_dependencies.dart';
import 'package:my_key_pocket/src/app/vault_controller.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/ports/vault_file_port.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/vault_codec.dart';

const testPassword = 'test-only master passphrase 2026';

class MemoryVaultFiles implements VaultFilePort {
  List<int>? bytes;
  bool cancelExport = false;
  int exports = 0;
  @override
  Future<bool> exportVault(
      {required EncryptedVault vault,
      required String suggestedFileName}) async {
    exports++;
    if (cancelExport) return false;
    bytes = VaultCodec.encode(vault);
    return true;
  }

  @override
  Future<EncryptedVault?> importVault() async =>
      bytes == null ? null : VaultCodec.decode(bytes!);
}

Future<VaultController> testController(
    {Directory? directory, MemoryVaultFiles? files}) async {
  final owned = directory == null;
  directory ??= await Directory.systemTemp.createTemp('mkp-test-');
  final controller = VaultController(await AppDependencies.local(
      directory: directory, files: files ?? MemoryVaultFiles()));
  await controller.initialize();
  final folder = directory;
  addTearDown(() async {
    controller.dispose();
    if (owned && await folder.exists()) await folder.delete(recursive: true);
  });
  return controller;
}
