import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:my_key_pocket/src/app/app_dependencies.dart';
import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/core/identifiers.dart';
import 'package:my_key_pocket/src/core/security_defaults.dart';
import 'package:my_key_pocket/src/domain/models/encrypted_vault.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';

class VaultController extends ChangeNotifier {
  VaultController(this.dependencies);
  final AppDependencies dependencies;
  bool ready = false;
  bool hasVault = false;
  bool busy = false;
  bool _disposed = false;
  int _epoch = 0;
  Timer? _timer;
  bool get isUnlocked => dependencies.lock.isUnlocked;
  List<VaultItem> get items => dependencies.lock.body.items;

  Future<T> _run<T>(Future<T> Function() operation) async {
    if (busy || _disposed)
      throw StateError('An operation is already in progress.');
    busy = true;
    notifyListeners();
    try {
      return await operation();
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> initialize() async {
    if (ready) return;
    await _run(() async {
      hasVault = await dependencies.storage.activeVaultExists();
      ready = true;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (dependencies.lock.shouldLock(
            now: DateTime.now(), delay: SecurityDefaults.autoLockDelay)) lock();
      });
    });
  }

  static void validateNewPassword(String password) {
    if (password.length > 1024 || password.runes.length < 12) {
      throw const MasterPasswordPolicyException();
    }
    final bytes = utf8.encode(password);
    try {
      if (bytes.length > 1024) throw const MasterPasswordPolicyException();
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  void _checkLockEpoch(int epoch) {
    if (_disposed ||
        epoch != _epoch ||
        dependencies.lock.backgroundLockDue(
            now: DateTime.now(), delay: SecurityDefaults.autoLockDelay)) {
      throw const VaultOperationLockedException();
    }
  }

  void _accept(VaultUnlockResult result, int epoch) {
    // Creation and import may already have committed the encrypted file.
    hasVault = true;
    try {
      _checkLockEpoch(epoch);
    } on VaultOperationLockedException {
      result.session.close();
      rethrow;
    }
    dependencies.lock.unlock(result, now: DateTime.now());
  }

  Future<void> create(String password) => _run(() async {
        validateNewPassword(password);
        final epoch = _epoch;
        final result = await dependencies.vaults.create(
            vaultId: newId(), vaultName: 'My Vault', masterPassword: password);
        _accept(result, epoch);
      });

  Future<void> unlock(String password) => _run(() async {
        final epoch = _epoch;
        _accept(await dependencies.vaults.unlockWithMasterPassword(password),
            epoch);
      });

  Future<void> saveItem(VaultItem item) => _run(() async {
        final epoch = _epoch;
        final body = dependencies.lock.body;
        final updated = body.items.any((v) => v.id == item.id)
            ? dependencies.items.update(body, item)
            : dependencies.items.add(body, item);
        await dependencies.vaults
            .save(body: updated, session: dependencies.lock.session);
        if (epoch == _epoch && !_disposed) {
          dependencies.lock.replaceBody(updated, now: DateTime.now());
        }
      });

  Future<void> deleteItem(String id) => _run(() async {
        final epoch = _epoch;
        final updated = dependencies.items.delete(dependencies.lock.body, id);
        await dependencies.vaults
            .save(body: updated, session: dependencies.lock.session);
        if (epoch == _epoch && !_disposed) {
          dependencies.lock.replaceBody(updated, now: DateTime.now());
        }
      });

  Future<bool> export(String password) => _run(() {
        if (!isUnlocked) throw const VaultOperationLockedException();
        final epoch = _epoch;
        return dependencies.transfers.export(
            masterPassword: password,
            now: DateTime.now(),
            checkAuthorization: () => _checkLockEpoch(epoch));
      });

  Future<EncryptedVault?> pickImport() =>
      _run(dependencies.transfers.pickImport);

  Future<void> import(EncryptedVault vault, String password) => _run(() async {
        final epoch = _epoch;
        final result = await dependencies.transfers.import(
            candidate: vault,
            masterPassword: password,
            checkAuthorization: () => _checkLockEpoch(epoch));
        _accept(result, epoch);
      });

  Future<void> changePassword(String oldPassword, String newPassword) =>
      _run(() async {
        validateNewPassword(newPassword);
        await dependencies.vaults.changeMasterPassword(
            session: dependencies.lock.session,
            oldMasterPassword: oldPassword,
            newMasterPassword: newPassword);
        lock();
      });

  void markInteraction() => dependencies.lock.markInteraction(DateTime.now());
  void background() => dependencies.lock.markBackgrounded(DateTime.now());
  void foreground() {
    final lockService = dependencies.lock;
    final now = DateTime.now();
    final delay = SecurityDefaults.autoLockDelay;
    final expired = lockService.shouldLock(now: now, delay: delay) ||
        (busy && lockService.backgroundLockDue(now: now, delay: delay));
    lockService.markForegrounded();
    if (expired) lock();
  }

  void lock() {
    _epoch++;
    dependencies.lock.lock();
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    dependencies.lock.lock();
    super.dispose();
  }
}
