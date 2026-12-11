"""Independent public test vectors; never use these fixed values for real vaults.

Run with .tooling/vector-python/bin/python tool/crypto_vectors.py to emit JSON.
Pass a Dart-generated .mkpvault file to cross-decrypt it using the same public
test password. Requires argon2-cffi and Python cryptography.
"""
import base64
import json
import sys

from argon2.low_level import Type, hash_secret_raw
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

PASSWORD = "independent public vector password"


def b64(value):
    return base64.b64encode(value).decode("ascii")


def aad(vault, wrap):
    if wrap:
        kdf = vault["kdf"]
        parts = ["mkp-wrap-v1", vault["format"], vault["version"],
                 vault["vaultId"], vault["vaultName"], kdf["type"],
                 kdf["version"], kdf["salt"], kdf["memoryCostKiB"],
                 kdf["timeCost"], kdf["parallelism"], vault["wrappedKey"]["algorithm"]]
    else:
        parts = ["mkp-payload-v1", vault["format"], vault["version"],
                 vault["vaultId"], vault["vaultName"], vault["payload"]["algorithm"]]
    return json.dumps(parts, separators=(",", ":"), ensure_ascii=True).encode()


def derive(vault):
    kdf = vault["kdf"]
    return hash_secret_raw(PASSWORD.encode(), base64.b64decode(kdf["salt"]),
                           kdf["timeCost"], kdf["memoryCostKiB"],
                           kdf["parallelism"], 32, Type.ID, version=kdf["version"])


if len(sys.argv) > 1:
    with open(sys.argv[1], "rb") as source:
        vault = json.load(source)
    wrapped = vault["wrappedKey"]
    key = AESGCM(derive(vault)).decrypt(base64.b64decode(wrapped["nonce"]),
        base64.b64decode(wrapped["ciphertext"]), aad(vault, True))
    payload = vault["payload"]
    body = json.loads(AESGCM(key).decrypt(base64.b64decode(payload["nonce"]),
        base64.b64decode(payload["ciphertext"]), aad(vault, False)))
    assert body == {"items": []}
    print("Independent Python decrypt of Dart vault: PASS")
else:
    salt, key = bytes(range(16)), bytes(range(32))
    vault = {"format": "mykeypocket-vault", "version": 1,
        "vaultId": "00112233-4455-4677-8899-aabbccddeeff", "vaultName": "My Vault",
        "kdf": {"type": "argon2id", "version": 19, "salt": b64(salt),
            "memoryCostKiB": 65536, "timeCost": 3, "parallelism": 1},
        "wrappedKey": {"algorithm": "aes-256-gcm", "nonce": b64(bytes(range(12))), "ciphertext": ""},
        "payload": {"algorithm": "aes-256-gcm", "nonce": b64(bytes(range(12, 24))), "ciphertext": ""}}
    kek = derive(vault)
    vault["wrappedKey"]["ciphertext"] = b64(AESGCM(kek).encrypt(bytes(range(12)), key, aad(vault, True)))
    vault["payload"]["ciphertext"] = b64(AESGCM(key).encrypt(bytes(range(12, 24)), b'{"items":[]}', aad(vault, False)))
    print(json.dumps({"masterPassword": PASSWORD, "derivedKeyHex": kek.hex(),
                      "body": {"items": []}, "vault": vault}, indent=2))
