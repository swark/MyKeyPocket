# .mkpvault v1 — POC format specification

Implemented profile: Argon2id v19 + AES-256-GCM envelope encryption. This is the
first interoperable POC format, with an independently generated Python fixture.
It has not received an independent security review.

## Container

UTF-8 JSON, maximum 16 MiB. All fields below are required; unknown top-level,
KDF, or AEAD-object keys are rejected. Object key order and whitespace do not
affect authentication.

~~~json
{
  "format": "mykeypocket-vault",
  "version": 1,
  "vaultId": "00112233-4455-4677-8899-aabbccddeeff",
  "vaultName": "My Vault",
  "kdf": {
    "type": "argon2id",
    "version": 19,
    "salt": "<standard padded base64, 16 bytes>",
    "memoryCostKiB": 65536,
    "timeCost": 3,
    "parallelism": 1
  },
  "wrappedKey": {
    "algorithm": "aes-256-gcm",
    "nonce": "<standard padded base64, 12 bytes>",
    "ciphertext": "<standard padded base64, 48 bytes>"
  },
  "payload": {
    "algorithm": "aes-256-gcm",
    "nonce": "<standard padded base64, 12 bytes>",
    "ciphertext": "<standard padded base64>"
  }
}
~~~

The public vault ID is a lowercase UUID v4. The name is fixed to the
non-sensitive constant "My Vault". Item titles, usernames, passwords, URLs,
notes, and tags occur only in the encrypted payload.

Only this exact KDF/algorithm profile is accepted by v1. Reject unsupported
parameters before running the KDF; never honor attacker-supplied memory sizes or
iteration counts. A future profile requires a deliberate format update.

## Keys and authentication

- Password: exact UTF-8 bytes, no trimming or Unicode normalization.
- KDF: Argon2id, version 0x13 (decimal 19), memory 65536 KiB, 3 passes, 1 lane,
  32-byte output. The salt is a fresh CSPRNG-generated 16-byte value.
- KEK: the KDF output. It wraps a fresh, independent 32-byte random DEK.
- Both wrapping and payload encryption use AES-256-GCM with a 12-byte CSPRNG
  nonce and a 16-byte authentication tag.
- Each ciphertext field contains encrypted bytes followed by the tag; the
  nonce is stored separately.
- Every save generates a fresh payload nonce. New vaults and master-password
  changes generate fresh salt, DEK, wrapping nonce, and payload nonce.
- Never return or decode plaintext before AEAD authentication succeeds.
- Wrong passwords and authentication failures use the same user-facing error.

The UI requires a master password of at least 12 characters. The crypto API
rejects empty passwords and values exceeding 1024 UTF-8 bytes.

## Associated data bytes

AAD is a fixed-order JSON **array**, not the serialized header object. Encode
with UTF-8, no whitespace, ordinary JSON string quoting, and decimal integers.
All allowed AAD strings in this profile are ASCII. Do not escape forward slashes.

DEK wrapping AAD, in exact order:

~~~text
["mkp-wrap-v1",format,version,vaultId,vaultName,kdf.type,kdf.version,kdf.salt,kdf.memoryCostKiB,kdf.timeCost,kdf.parallelism,wrappedKey.algorithm]
~~~

Payload AAD:

~~~text
["mkp-payload-v1",format,version,vaultId,vaultName,payload.algorithm]
~~~

The nonce is already an authenticated input of GCM. These separate AAD domains
bind the public metadata to the encrypted object and prevent mixing containers
with different identities. They do not protect against replaying a complete old
valid vault; there is no server or trusted cross-device rollback counter.

## Decrypted payload

UTF-8 JSON containing an items array. Item fields are id, type ("login"), title,
username, password, url, notes, tags, createdAt, updatedAt. Times serialize in UTC.
All secret values are preserved exactly except UI title/tag whitespace cleanup.

Validation limits:

| Resource | Limit |
|---|---|
| Container bytes | 16 MiB |
| Decrypted payload bytes | 8 MiB |
| JSON nesting depth | 12 |
| Items | 10,000; unique nonempty IDs |
| Item ID / title length | 128 / 1,024 |
| Username / password length | 4,096 / 4,096 |
| URL / notes length | 8,192 / 65,536 |
| Tags per item / tag length | 100 / 256 |

String limits use Dart UTF-16 code units. Updated time cannot precede creation.
The bounds are applied before KDF allocation and after authenticated body
decoding as appropriate. The OS reader also checks byte size before loading
external files.

## Storage and transactions

Only encrypted containers are written to local storage, rollback files, or
export staging files. Atomic local replacement uses a flushed pending file
followed by a same-directory rename.

Import verifies the entire candidate before creating a rollback journal or
changing the active vault. Replacement and password changes use an encrypted
rollback journal. Deleting the journal is the commit point. If the process
stops before commit, initialization restores the journal before opening the
active vault.

Master-password changes rotate the DEK and re-encrypt the body, then wrap the
new DEK under a fresh password-derived KEK. The old session is closed on commit.
Old unlock material cannot decrypt the new file. Existing exported backups
remain encrypted with their old password and must be managed by the user.
Deletion does not promise forensic erasure from flash storage or cloud history.

## Interoperability fixtures

- test/fixtures/vault-v1-python.json: public fixed-key fixture, generated with
  argon2-cffi and Python cryptography, and decrypted in Dart tests.
- tool/crypto_vectors.py: independent generator and decoder.
- tool/crypto_probe.dart: emits a fresh Dart vault with the public vector
  password for the Python decoder.

~~~sh
dart run tool/crypto_probe.dart
.tooling/vector-python/bin/python tool/crypto_vectors.py build/crypto/dart-vector.mkpvault
~~~

Fixed salts, nonces, keys, and passwords in fixtures are for testing only.
Production randomness comes exclusively from Random.secure().
