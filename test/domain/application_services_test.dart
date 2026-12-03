import 'package:flutter_test/flutter_test.dart';
import 'package:my_key_pocket/src/application/services/item_service.dart';
import 'package:my_key_pocket/src/application/services/lock_service.dart';
import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';
import 'package:my_key_pocket/src/domain/models/vault_session.dart';

void main() {
  group('ItemService', () {
    final now = DateTime.utc(2026, 8, 27);
    final item = VaultItem(
      id: 'item-1',
      type: VaultItemType.login,
      title: 'Example Account',
      username: 'alice',
      password: 'secret',
      url: 'https://example.com',
      notes: '',
      tags: const ['Personal'],
      createdAt: now,
      updatedAt: now,
    );
    const service = ItemService();

    test('searches supported fields case-insensitively', () {
      final body = service.add(VaultBody.empty(), item);

      expect(service.search(body, 'EXAMPLE'), [item]);
      expect(service.search(body, 'alice'), [item]);
      expect(service.search(body, 'personal'), [item]);
      expect(service.search(body, 'missing'), isEmpty);
    });

    test('rejects duplicate item identifiers', () {
      final body = service.add(VaultBody.empty(), item);

      expect(() => service.add(body, item), throwsStateError);
    });
  });

  group('LockService', () {
    test('closes the session and drops decrypted state on lock', () {
      final session = _FakeVaultSession('vault-1');
      final service = LockService()
        ..unlock(
          VaultUnlockResult(body: VaultBody.empty(), session: session),
          now: DateTime.utc(2026, 8, 27),
        );

      service.lock();

      expect(service.isUnlocked, isFalse);
      expect(session.isClosed, isTrue);
      expect(() => service.body, throwsStateError);
    });

    test('locks at the configured inactivity threshold', () {
      final service = LockService()
        ..unlock(
          VaultUnlockResult(
            body: VaultBody.empty(),
            session: _FakeVaultSession('vault-1'),
          ),
          now: DateTime.utc(2026, 8, 27, 12),
        );

      expect(
        service.shouldLock(
          now: DateTime.utc(2026, 8, 27, 12, 1),
          delay: const Duration(minutes: 1),
        ),
        isTrue,
      );
    });

    test('unlock and repeated background events keep the original deadline',
        () {
      final start = DateTime.utc(2026, 12, 3);
      const delay = Duration(minutes: 1);
      final service = LockService()
        ..markBackgrounded(start)
        ..markBackgrounded(start.add(const Duration(seconds: 55)))
        ..unlock(
          VaultUnlockResult(
            body: VaultBody.empty(),
            session: _FakeVaultSession('vault-1'),
          ),
          now: start.add(const Duration(seconds: 58)),
        );
      final deadline = start.add(delay);
      expect(service.shouldLock(now: deadline, delay: delay), isTrue);
      service.lock();
      expect(service.backgroundLockDue(now: deadline, delay: delay), isTrue);
      service.markForegrounded();
      expect(service.backgroundLockDue(now: deadline, delay: delay), isFalse);
    });
  });
}

final class _FakeVaultSession implements VaultSession {
  _FakeVaultSession(this.vaultId);

  @override
  final String vaultId;

  @override
  bool isClosed = false;

  @override
  void close() => isClosed = true;
}
