# ADR 0002: Argon2id, AES-GCM, and manual file-provider backups

- Status: implemented for the iOS POC
- Date: 2026-10-30

Use the Apache-2.0 cryptography 2.9.0 Dart package, pinned by pubspec.lock.
Argon2id and AES-256-GCM are implemented in Dart; no primitive is implemented
in application code. AES-256-GCM is one of the PRD's permitted AEAD choices.

Argon2id uses 64 MiB, 3 passes, 1 lane, version 19, with a 32-byte output.
It runs in a worker isolate so the Flutter UI remains responsive. The v1 reader
accepts only the fixed profile and validates byte/nesting limits before KDF work.
Independent Python argon2-cffi and cryptography fixtures verify interoperability
in both directions; tests also cover authentication failure, bounds, key rotation,
closed/stale sessions, encrypted rollback, and crash recovery. This testing does
not constitute an independent security audit.

Master-password changes generate a new DEK and re-encrypt the payload, rather
than just rewrapping the old DEK. This makes old device unlock material ineffective
against the new file. Existing exported files retain their original password.

Manual backups use iOS UIDocumentPickerViewController, including iCloud Drive
and enabled third-party providers such as Google Drive. MyKeyPocket receives no
provider login credentials or OAuth tokens. It writes only encrypted files and
receives a picker completion result; the provider manages remote upload and its
status. Automatic synchronization, provider APIs, and conflict resolution are
out of scope. Actual provider-account transfers require separate device testing.

The document reader coordinates security-scoped access and enforces the extension
and size cap before passing bytes to the authenticated Dart decoder. Private live
vault storage is excluded from automatic device backups. Export staging files are
deleted on completion/cancellation and stale staging folders are cleaned at startup.
