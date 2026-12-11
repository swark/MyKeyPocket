import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';

abstract interface class VaultFilePort {
  /// True after the system picker confirms export; false on cancellation.
  Future<bool> exportVault({
    required EncryptedVault vault,
    required String suggestedFileName,
  });

  /// Returns null when the system picker is cancelled.
  Future<EncryptedVault?> importVault();
}
