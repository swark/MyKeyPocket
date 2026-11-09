import 'dart:io';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/dart_crypto_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/vault_codec.dart';

Future<void> main() async {
  final timer = Stopwatch()..start();
  final result = await const DartCryptoAdapter().createVault(
      vaultId: '00112233-4455-4677-8899-aabbccddeeff',
      vaultName: 'My Vault',
      body: VaultBody.empty(),
      masterPassword: 'independent public vector password');
  final directory = Directory('build/crypto')..createSync(recursive: true);
  await File('${directory.path}/dart-vector.mkpvault')
      .writeAsBytes(VaultCodec.encode(result.encryptedVault), flush: true);
  result.unlockedVault.session.close();
  stdout
      .writeln('Argon2id + AES-GCM creation: ${timer.elapsedMilliseconds} ms');
}
