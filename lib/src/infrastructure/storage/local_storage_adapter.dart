import 'dart:io';
import 'dart:typed_data';

import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/ports/storage_port.dart';
import 'package:my_key_pocket/src/infrastructure/crypto/vault_codec.dart';

final class LocalStorageAdapter implements StoragePort {
  LocalStorageAdapter(this.directory);
  final Directory directory;
  Future<void> _queue = Future<void>.value();
  Future<void>? _ready;
  File get _active => File(directory.path + '/active.mkpvault');
  File get _backup => File(directory.path + '/rollback.mkpvault');

  Future<void> _replace(File target, List<int> bytes) async {
    final pending = File(target.path + '.pending');
    await pending.writeAsBytes(bytes, flush: true);
    await pending.rename(target.path);
  }

  Future<Uint8List> _readBounded(File file) async {
    const maxBytes = VaultCodec.maxFileBytes;
    if (await file.length() > maxBytes) {
      throw const FormatException('Vault file is too large.');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.openRead(0, maxBytes + 1)) {
      if (bytes.length + chunk.length > maxBytes) {
        throw const FormatException('Vault file is too large.');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<void> _prepare() async {
    await directory.create(recursive: true);
    // A journal means the previous operation did not commit. Recover first.
    if (await _backup.exists()) {
      final bytes = await _readBounded(_backup);
      VaultCodec.decode(bytes);
      await _replace(_active, bytes);
      await _backup.delete();
    }
  }

  Future<T> _run<T>(Future<T> Function() operation) {
    final next = _queue.then((_) async {
      await (_ready ??= _prepare());
      return operation();
    });
    _queue = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  @override
  Future<bool> activeVaultExists() => _run(() => _active.exists());

  @override
  Future<EncryptedVault?> readActiveVault() => _run(() async {
        if (!await _active.exists()) return null;
        return VaultCodec.decode(await _readBounded(_active));
      });

  @override
  Future<void> writeActiveVaultAtomically(EncryptedVault vault) =>
      _run(() => _replace(_active, VaultCodec.encode(vault)));

  @override
  Future<TemporaryBackupToken?> createTemporaryBackup() => _run(() async {
        if (!await _active.exists()) return null;
        if (await _backup.exists())
          throw StateError('A vault transaction is in progress.');
        await _replace(_backup, await _readBounded(_active));
        return const TemporaryBackupToken('rollback');
      });

  void _check(TemporaryBackupToken token) {
    if (token.value != 'rollback') throw ArgumentError('Invalid backup token.');
  }

  @override
  Future<void> restoreTemporaryBackup(TemporaryBackupToken token) =>
      _run(() async {
        _check(token);
        final bytes = await _readBounded(_backup);
        VaultCodec.decode(bytes);
        await _replace(_active, bytes);
      });

  @override
  Future<void> deleteTemporaryBackup(TemporaryBackupToken token) =>
      _run(() async {
        _check(token);
        if (await _backup.exists()) await _backup.delete();
      });
}
