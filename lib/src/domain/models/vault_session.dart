import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';

/// Opaque capability held only while a vault is unlocked.
///
/// Concrete crypto adapters own the secret bytes. Application and UI code can
/// pass this handle back to crypto-port operations but cannot read the DEK.
abstract interface class VaultSession {
  String get vaultId;

  bool get isClosed;

  void close();
}

class VaultUnlockResult {
  const VaultUnlockResult({
    required this.body,
    required this.session,
  });

  final VaultBody body;
  final VaultSession session;
}

class VaultCreationResult {
  const VaultCreationResult({
    required this.encryptedVault,
    required this.unlockedVault,
  });

  final EncryptedVault encryptedVault;
  final VaultUnlockResult unlockedVault;
}
