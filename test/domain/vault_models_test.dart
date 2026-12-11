import 'package:flutter_test/flutter_test.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';

void main() {
  test('vault body survives a JSON round trip', () {
    final body = VaultBody(
      items: [
        VaultItem(
          id: 'item-1',
          type: VaultItemType.login,
          title: 'Example',
          username: 'person@example.com',
          password: 'correct horse battery staple',
          url: 'https://example.com',
          notes: 'private',
          tags: const ['personal'],
          createdAt: DateTime.utc(2026, 8, 27),
          updatedAt: DateTime.utc(2026, 8, 28),
        ),
      ],
    );

    final decoded = VaultBody.fromJson(body.toJson());

    expect(decoded.items, hasLength(1));
    expect(decoded.items.single.title, 'Example');
    expect(decoded.items.single.tags, ['personal']);
    expect(decoded.toJson(), body.toJson());
  });

  test('encrypted envelope survives a JSON round trip', () {
    const vault = EncryptedVault(
      format: EncryptedVault.currentFormat,
      version: EncryptedVault.currentVersion,
      vaultId: 'vault-1',
      vaultName: 'My Vault',
      kdf: KdfParameters(
        type: 'argon2id',
        version: 1,
        saltBase64: 'c2FsdA==',
        memoryCostKiB: 65536,
        timeCost: 3,
        parallelism: 1,
      ),
      wrappedKey: AeadPayload(
        algorithm: 'aes-256-gcm',
        nonceBase64: 'bm9uY2U=',
        ciphertextBase64: 'd3JhcHBlZA==',
      ),
      payload: AeadPayload(
        algorithm: 'aes-256-gcm',
        nonceBase64: 'bm9uY2Uy',
        ciphertextBase64: 'Y2lwaGVydGV4dA==',
      ),
    );

    final decoded = EncryptedVault.fromJson(vault.toJson());

    expect(decoded.vaultId, vault.vaultId);
    expect(decoded.wrappedKey.ciphertextBase64, 'd3JhcHBlZA==');
    expect(decoded.toJson(), vault.toJson());
  });
}
