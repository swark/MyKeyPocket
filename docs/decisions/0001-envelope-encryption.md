# ADR 0001: Use envelope encryption

- Status: accepted
- Date: 2026-10-25

## Context

The PRD requires biometric unlock without storing the master password, saving an
edited vault after biometric unlock, and invalidating biometric unlock after a
master-password change. A design where the password-derived key directly encrypts
the vault cannot satisfy all three cleanly with the original minimal interface.

## Decision

Use a random DEK for vault payloads. Derive a KEK from the master password with
Argon2id and use it to wrap the DEK. Keep the unlocked DEK behind an opaque crypto
session. Device-protected biometric material can restore that session locally.

## Consequences

- The v1 header gains a `wrappedKey` AEAD object.
- Saving after biometric unlock does not require the master password.
- Implementation update, 2026-10-30: changing the master password rotates the
  DEK as well as the KEK and re-encrypts the payload. Rewrapping alone would leave
  previously released unlock material effective. The transaction uses an
  encrypted rollback file and closes the old session on commit.
- Session key memory requires best-effort zeroization and careful lifecycle work.
- The format requires separate wrapping and payload nonces and test vectors.
