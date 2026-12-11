import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_key_pocket/src/application/services/export_import_service.dart';
import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';
import 'package:my_key_pocket/src/domain/ports/storage_port.dart';
import 'package:my_key_pocket/src/infrastructure/biometric/disabled_biometric_adapter.dart';
import 'package:my_key_pocket/src/infrastructure/storage/local_storage_adapter.dart';

import '../support/test_vault.dart';

void main() {
  test(
      'encrypted backup restores on another local store without the original session',
      () async {
    final files = MemoryVaultFiles();
    final source = await testController(files: files);
    await source.create(testPassword);
    final now = DateTime.now().toUtc();
    await source.saveItem(VaultItem(
        id: 'item',
        type: VaultItemType.login,
        title: 'Backup account',
        username: 'public-test-user',
        password: 'only-a-fixture',
        url: '',
        notes: '',
        tags: const [],
        createdAt: now,
        updatedAt: now));
    await expectLater(
        source.export('wrong password'), throwsA(isA<InvalidVaultException>()));
    expect(files.exports, 0);
    expect(await source.export(testPassword), isTrue);
    source.lock();

    final destination = await testController(files: files);
    final candidate = await destination.pickImport();
    await destination.import(candidate!, testPassword);
    expect(destination.items.single.password, 'only-a-fixture');
    destination.lock();
    await destination.unlock(testPassword);
    expect(destination.items.single.title, 'Backup account');
  });

  test('wrong backup password never changes the existing active vault',
      () async {
    final source = await testController();
    await source.create(testPassword);
    final before = (await source.dependencies.storage.readActiveVault())!;
    await expectLater(source.import(before, 'incorrect'),
        throwsA(isA<InvalidVaultException>()));
    expect((await source.dependencies.storage.readActiveVault())!.toJson(),
        before.toJson());
    expect(source.isUnlocked, isTrue);
  });

  test('replacement write failure rolls back the previous encrypted file',
      () async {
    final controller = await testController();
    await controller.create(testPassword);
    final original = (await controller.dependencies.storage.readActiveVault())!;
    final other = await testController();
    await other.create('another fixture master password');
    final candidate = (await other.dependencies.storage.readActiveVault())!;
    final faulty = _FailingStorage(controller.dependencies.storage)
      ..failNextWrite = true;
    final service = ExportImportService(
        crypto: controller.dependencies.crypto,
        storage: faulty,
        biometric: const DisabledBiometricAdapter(),
        files: MemoryVaultFiles());
    await expectLater(
        service.import(
            candidate: candidate,
            masterPassword: 'another fixture master password'),
        throwsA(isA<FileSystemException>()));
    expect((await faulty.readActiveVault())!.toJson(), original.toJson());
  });

  test(
      'interrupted replacement is recovered from its encrypted journal on restart',
      () async {
    final directory = await Directory.systemTemp.createTemp('mkp-crash-');
    addTearDown(() => directory.delete(recursive: true));
    final controller = await testController(directory: directory);
    await controller.create(testPassword);
    final storage = controller.dependencies.storage;
    final original = (await storage.readActiveVault())!;
    await storage.createTemporaryBackup();
    final changed = await controller.dependencies.crypto.changeMasterPassword(
        currentVault: original,
        session: controller.dependencies.lock.session,
        newMasterPassword: 'replacement fixture password');
    await storage.writeActiveVaultAtomically(changed);
    final restarted = LocalStorageAdapter(directory);
    expect((await restarted.readActiveVault())!.toJson(), original.toJson());
    expect(await File(directory.path + '/rollback.mkpvault').exists(), isFalse);
  });

  test(
      'cancelled export reports cancellation and leaves the active vault intact',
      () async {
    final files = MemoryVaultFiles()..cancelExport = true;
    final controller = await testController(files: files);
    await controller.create(testPassword);
    final original = (await controller.dependencies.storage.readActiveVault())!;
    expect(await controller.export(testPassword), isFalse);
    expect(files.bytes, isNull);
    expect((await controller.dependencies.storage.readActiveVault())!.toJson(),
        original.toJson());
  });

  test('locking during export verification prevents opening the picker',
      () async {
    final files = MemoryVaultFiles();
    final controller = await testController(files: files);
    await controller.create(testPassword);

    final pending = controller.export(testPassword);
    controller.lock();
    await expectLater(pending, throwsA(isA<VaultOperationLockedException>()));
    expect(files.exports, 0);
    expect(controller.isUnlocked, isFalse);
  });

  test('locking during import preserves the existing vault', () async {
    final controller = await testController();
    await controller.create(testPassword);
    final storage = controller.dependencies.storage;
    final original = (await storage.readActiveVault())!;
    final other = await testController();
    await other.create(testPassword);
    final replacement = (await other.dependencies.storage.readActiveVault())!;

    final pending = controller.import(replacement, testPassword);
    controller.lock();
    await expectLater(pending, throwsA(isA<VaultOperationLockedException>()));
    expect((await storage.readActiveVault())!.vaultId, original.vaultId);
    expect(controller.isUnlocked, isFalse);
  });

  test('creation committed during lock can be unlocked without a restart',
      () async {
    final controller = await testController();
    final pending = controller.create(testPassword);
    controller.lock();
    await expectLater(pending, throwsA(isA<VaultOperationLockedException>()));
    expect(controller.hasVault, isTrue);
    expect(controller.isUnlocked, isFalse);
    await controller.unlock(testPassword);
    expect(controller.isUnlocked, isTrue);
  });
}

class _FailingStorage implements StoragePort {
  _FailingStorage(this.inner);
  final StoragePort inner;
  bool failNextWrite = false;
  @override
  Future<bool> activeVaultExists() => inner.activeVaultExists();
  @override
  Future<EncryptedVault?> readActiveVault() => inner.readActiveVault();
  @override
  Future<TemporaryBackupToken?> createTemporaryBackup() =>
      inner.createTemporaryBackup();
  @override
  Future<void> restoreTemporaryBackup(TemporaryBackupToken token) =>
      inner.restoreTemporaryBackup(token);
  @override
  Future<void> deleteTemporaryBackup(TemporaryBackupToken token) =>
      inner.deleteTemporaryBackup(token);
  @override
  Future<void> writeActiveVaultAtomically(EncryptedVault vault) async {
    await inner.writeActiveVaultAtomically(vault);
    if (failNextWrite) {
      failNextWrite = false;
      throw const FileSystemException('Simulated replacement failure');
    }
  }
}
