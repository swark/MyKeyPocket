import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';

class LockService {
  VaultBody? _body;
  VaultSession? _session;
  DateTime? _backgroundedAt;
  DateTime? _lastInteractionAt;

  bool get isUnlocked => _body != null && _session != null;

  VaultBody get body {
    final value = _body;
    if (value == null) {
      throw StateError('The vault is locked.');
    }
    return value;
  }

  VaultSession get session {
    final value = _session;
    if (value == null) {
      throw StateError('The vault is locked.');
    }
    return value;
  }

  void unlock(VaultUnlockResult result, {required DateTime now}) {
    lock();
    _body = result.body;
    _session = result.session;
    _lastInteractionAt = now.toUtc();
  }

  void replaceBody(VaultBody body, {required DateTime now}) {
    if (!isUnlocked) {
      throw StateError('The vault is locked.');
    }
    _body = body;
    _lastInteractionAt = now.toUtc();
  }

  void markInteraction(DateTime now) {
    if (isUnlocked) {
      _lastInteractionAt = now.toUtc();
    }
  }

  void markBackgrounded(DateTime now) {
    _backgroundedAt ??= now.toUtc();
  }

  void markForegrounded() {
    _backgroundedAt = null;
  }

  bool backgroundLockDue({required DateTime now, required Duration delay}) {
    final backgroundedAt = _backgroundedAt;
    return backgroundedAt != null &&
        !backgroundedAt.isAfter(now.toUtc().subtract(delay));
  }

  bool shouldLock({required DateTime now, required Duration delay}) {
    if (!isUnlocked) {
      return false;
    }
    if (delay == Duration.zero) {
      return true;
    }

    final threshold = now.toUtc().subtract(delay);
    final lastInteractionAt = _lastInteractionAt;
    return backgroundLockDue(now: now, delay: delay) ||
        (lastInteractionAt != null && !lastInteractionAt.isAfter(threshold));
  }

  void lock() {
    _session?.close();
    _session = null;
    _body = null;
    _lastInteractionAt = null;
  }
}
