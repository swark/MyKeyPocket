# MyKeyPocket architecture

Status: iOS encryption and manual-backup POC, updated 2026-10-30.

## Goals

The architecture enforces the PRD's most important constraints before feature
work begins:

- UI and business logic do not import cryptographic packages.
- No application service stores a master password.
- A biometric unlock remains device-local and is not a recovery mechanism.
- The active vault is replaced atomically.
- Import and master-password changes have encrypted rollback points.
- Locked state contains neither a decrypted body nor a usable vault session.
- Missing security-critical integrations fail closed.

## Dependency direction

```text
Flutter presentation
       |
       v
Application services --------------------+
       |                                  |
       v                                  v
Domain models                         Domain ports
                                          ^
                                          |
                              Infrastructure adapters
```

The domain has no dependency on Flutter or infrastructure packages. Application
services depend only on domain types and ports. The app composition root selects
adapter implementations.

## Package map

```text
lib/
  main.dart
  src/
    app/                 routing and dependency composition
    application/services use-case orchestration
    core/                shared errors and safe defaults
    domain/models/       decrypted and encrypted data contracts
    domain/ports/        Crypto, Storage, Biometric, Files, Clipboard
    infrastructure/      Dart and platform adapter implementations
    presentation/        screens and privacy overlay
```

## Envelope encryption

MyKeyPocket uses two different keys:

1. A cryptographically random 256-bit data encryption key (DEK) encrypts the
   serialized vault body.
2. Argon2id derives a key encryption key (KEK) from the master password and a
   per-vault salt.
3. The KEK wraps the DEK with an AEAD operation.
4. The master password and KEK are discarded after unlock.
5. An in-memory `VaultSession` owns the DEK while the app is unlocked. It is an
   opaque capability to all non-crypto layers.

This resolves two requirements that conflict under direct password-based vault
encryption: biometric unlock must work without storing the master password, and
an unlocked vault must be saveable after biometric unlock.

### Master-password unlock

```text
master password -> Argon2id -> KEK -> unwrap DEK -> decrypt body
                                              |
                                              +-> opaque VaultSession
```

### Biometric unlock

After a successful master-password unlock, the crypto adapter exports device-
local unlock material. The biometric adapter stores it behind iOS Keychain or
Android Keystore authentication. A later biometric unlock releases that material
to the crypto adapter, which reconstructs an opaque session and decrypts the
payload. Application and UI layers never inspect the bytes.

The current POC deliberately disables biometric enrollment. On master-password
changes the crypto adapter rotates both DEK and KEK and re-encrypts the body;
old unlock material is therefore cryptographically invalidated too. Any
platform biometric material is deleted before the new envelope becomes active.

## Session and lock boundary

`LockService` owns the decrypted `VaultBody` and opaque `VaultSession`. Manual
lock, timeout, or lifecycle lock closes the session and drops both references.
The concrete crypto session must overwrite key buffers on `close()` as a best-
effort defense; Dart cannot guarantee that garbage-collected copies never exist.

The Flutter `PrivacyShield` covers content whenever the lifecycle is not resumed.
Android also sets a native secure-window flag. iOS adds an opaque window cover
from its native scene lifecycle, with an XCTest for cover behavior. These native
protections complement the Flutter overlay because Flutter lifecycle timing
alone cannot guarantee that the OS never captures an earlier frame. Physical-
device app-switcher behavior still needs verification during Security Polish.

## Atomic operations

The `StoragePort` exposes atomic replacement rather than generic file writes.

- Save writes a new encrypted file and atomically replaces the active one.
- Change password verifies the old password, creates an encrypted rollback
  journal, rotates the DEK/KEK, invalidates biometric material, and atomically
  writes the new vault. Deleting the journal commits the operation.
- Import fully parses, authenticates, and decrypts the candidate before creating
  a backup or modifying the active vault.
- If a mutating step fails, the backup is restored.

Temporary backups are internal recovery artifacts, not user-visible history.

## Adapter status

| Port | Initial adapter | Status |
|---|---|---|
| `CryptoPort` | `DartCryptoAdapter` | Argon2id + AES-256-GCM; independent vectors |
| `StoragePort` | `LocalStorageAdapter` | atomic encrypted files and crash rollback |
| `BiometricPort` | `DisabledBiometricAdapter` | unavailable; no material enrolled |
| `VaultFilePort` | `PlatformVaultFileAdapter` | iOS Files picker and file providers |
| `ClipboardPort` | `SystemClipboardAdapter` | basic Flutter adapter |

The POC now has executable crypto and interoperability tests; it has not received
an independent security review.

## Next implementation slice

1. Verify cloud-provider upload/download on a signed-in iPhone using the
   [backup walkthrough](crypto-backup-poc.md).
2. Calibrate Argon2 latency and memory use on physical devices; review the crypto
   format and implementations independently.
3. Implement device-protected biometric enrollment and re-authentication.
4. Add AutoFill as a separate credential-provider extension after vault storage
   and key-sharing policies are reviewed.
5. Implement the corresponding Android private-storage and file-picker bridge.
