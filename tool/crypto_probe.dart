import 'dart:io';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/dart_crypto_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/vault_codec.dart';

const _fixturePassword = 'independent public vector password';

Future<void> main() async {
  final timer = Stopwatch()..start();
  final result = await const DartCryptoAdapter().createVault(
      vaultId: '00112233-4455-4677-8899-aabbccddeeff',
      vaultName: 'My Vault',
      body: VaultBody.empty(),
      masterPassword: _fixturePassword);
  timer.stop();
  stdout.writeln('Empty vault creation: ${timer.elapsedMilliseconds} ms');
  final directory = Directory('build/crypto')..createSync(recursive: true);
  result.unlockedVault.session.close();
  await File('${directory.path}/dart-vector.mkpvault')
      .writeAsBytes(VaultCodec.encode(result.encryptedVault), flush: true);

  const crypto = DartCryptoAdapter();
  final samples = <int>[];
  for (var i = 0; i < 5; i++) {
    timer
      ..reset()
      ..start();
    final unlocked = await crypto.unlockWithMasterPassword(
        vault: result.encryptedVault, masterPassword: _fixturePassword);
    unlocked.session.close();
    timer.stop();
    samples.add(timer.elapsedMilliseconds);
  }
  samples.sort();
  stdout.writeln(
      'Empty vault unlock: median ${samples[2]} ms, range ${samples.first}–${samples.last} ms (5 runs)');
}
