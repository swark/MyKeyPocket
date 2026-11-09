# Encryption and cloud-backup POC

This extends the iOS POC with a working local encrypted vault and manual backup
and restore through the system Files interface.

## Included

- Create a single active vault after password confirmation and the no-recovery acknowledgement.
- Unlock with the master password, add/edit/delete/search login items, generate
  passwords, manually lock, and lock after one minute of background/inactivity.
- Persist only authenticated ciphertext using Argon2id + AES-256-GCM.
- Export an encrypted .mkpvault after re-entering the master password.
- Restore a chosen .mkpvault only after full authentication and decryption.
- Keep an encrypted rollback journal for replacement and password changes.
- Change the master password with a fresh DEK, then close the current session.

Face ID, AutoFill, automatic cloud synchronization, and direct provider APIs
remain outside this slice. The Android runner is retained, but the new native
Files/storage bridge currently targets iOS.

## Back up to iCloud Drive or Google Drive

1. In MyKeyPocket, create a vault and save a test login item.
2. Open Settings → Export encrypted backup and re-enter the master password.
3. In the system destination picker, choose iCloud Drive or Google Drive and
   confirm Save/Export.
4. Check the file provider's upload status. An exported file being accepted by
   Files is not a receipt that a remote server finished uploading it.

For iCloud Drive, the device must be signed into an Apple Account with iCloud
Drive enabled. For Google Drive, install the Drive app, sign in, then enable
Drive under Files → Browse → More → Edit. Providers shown by the system depend
on the device setup. No Google or Apple account credentials enter MyKeyPocket.

To restore, choose Restore encrypted backup from onboarding, unlock, or settings.
Confirm replacement when a local vault exists, select the file in Files, and
enter that file's master password. A failed/cancelled import preserves the
existing vault.

The local active vault lives under private Application Support, excluded from
automatic iOS backup. Exported backup copies are created only at the user's
request. Do not expose the live vault directory through Files sharing.

## Native file boundary

UIDocumentPickerViewController handles destination selection and provider
authorization. Export uses forExporting with asCopy enabled, staging ciphertext
in an app-private temporary folder. Completion and cancellation remove that
staging folder. Import uses a security-scoped URL and NSFileCoordinator on a
background queue, checks the file extension and byte length, and returns only
the encrypted bytes to Dart for validation.

No plaintext file or master-password file is generated. Export filenames contain
only a date. Google Drive / iCloud integration is the iOS file-provider workflow,
not automatic synchronization or an app-owned API session.

## Verification

Automated tests cover:

- Real KDF and AEAD round trips; wrong passwords; ciphertext/identity tampering;
  KDF resource bounds; fresh save nonces; closed/stale sessions.
- Password changes invalidate the old password and old unlock material.
- Python → Dart and Dart → Python interoperability.
- Export re-authentication, cancellation, restore into another store, failed
  replacement rollback, and recovery of interrupted transactions.
- iPhone UI creation, save, encrypted backup/restore, restart, and unlock. These
  deterministic integration tests substitute a memory file provider while using
  real cryptography and on-device file storage.
- Separate native XCTest checks exercise the real system export picker and
  cancellation, coordinated import reads, file-size/extension limits, and the
  scene privacy cover.

Actual upload/download against a signed-in iCloud or Google Drive account still
requires device/account verification. The simulator tests do not claim a remote
cloud upload occurred.

Current results: static analysis clean; 21 unit/widget/application tests, 3
on-simulator integration tests, and 4 native XCTest cases passed. The final
native report is `build/ios/poc-crypto-native-final.xcresult`.

## Design references

- [Cryptography Dart package](https://pub.dev/packages/cryptography)
- [Apple document picker](https://developer.apple.com/documentation/uikit/uidocumentpickerviewcontroller)
- [Enable third-party cloud locations in Files](https://support.apple.com/en-us/102238)
- [Vault v1 wire specification](vault-format-v1.md)
