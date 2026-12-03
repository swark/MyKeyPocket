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

Development check: `dart run tool/crypto_probe.dart` measures empty-vault
creation and five unlocks with a public fixture. Use release builds on the
oldest supported physical devices to measure latency and peak memory before
selecting any future KDF profile. RFC 9106's memory-constrained recommendation
uses four lanes. The v1 format uses one lane.

Review priorities are offline guessing of backups, GCM nonce uniqueness per
key, key and plaintext lifetime, and rejection of malformed imports. Authenticated
backup data still needs bounds and schema validation. The app wipes mutable byte
buffers it owns. Dart strings, parsed objects, and library internals have their
own memory lifetimes. The v1 format authenticates file contents, while a complete
older valid backup can still be restored.

References: [RFC 9106 §7.4](https://www.rfc-editor.org/rfc/rfc9106.html#section-7.4)
and [NIST SP 800-38D](https://csrc.nist.gov/pubs/sp/800/38/d/final).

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
