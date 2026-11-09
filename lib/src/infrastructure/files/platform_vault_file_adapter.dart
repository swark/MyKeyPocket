import 'package:flutter/services.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/ports/vault_file_port.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/vault_codec.dart';

final class PlatformVaultFileAdapter implements VaultFilePort {
  const PlatformVaultFileAdapter();
  static const channel = MethodChannel('dev.mykeypocket/vault_files');

  @override
  Future<bool> exportVault(
      {required EncryptedVault vault,
      required String suggestedFileName}) async {
    return await channel.invokeMethod<bool>('exportVault', {
          'bytes': VaultCodec.encode(vault),
          'fileName': suggestedFileName,
        }) ??
        false;
  }

  @override
  Future<EncryptedVault?> importVault() async {
    final bytes = await channel.invokeMethod<Uint8List>('importVault');
    return bytes == null ? null : VaultCodec.decode(bytes);
  }
}
