class KdfParameters {
  const KdfParameters({
    required this.type,
    required this.version,
    required this.saltBase64,
    required this.memoryCostKiB,
    required this.timeCost,
    required this.parallelism,
  });

  factory KdfParameters.fromJson(Map<String, Object?> json) {
    return KdfParameters(
      type: json['type']! as String,
      version: json['version']! as int,
      saltBase64: json['salt']! as String,
      memoryCostKiB: json['memoryCostKiB']! as int,
      timeCost: json['timeCost']! as int,
      parallelism: json['parallelism']! as int,
    );
  }

  final String type;
  final int version;
  final String saltBase64;
  final int memoryCostKiB;
  final int timeCost;
  final int parallelism;

  Map<String, Object?> toJson() {
    return {
      'type': type,
      'version': version,
      'salt': saltBase64,
      'memoryCostKiB': memoryCostKiB,
      'timeCost': timeCost,
      'parallelism': parallelism,
    };
  }
}

class AeadPayload {
  const AeadPayload({
    required this.algorithm,
    required this.nonceBase64,
    required this.ciphertextBase64,
  });

  factory AeadPayload.fromJson(Map<String, Object?> json) {
    return AeadPayload(
      algorithm: json['algorithm']! as String,
      nonceBase64: json['nonce']! as String,
      ciphertextBase64: json['ciphertext']! as String,
    );
  }

  final String algorithm;
  final String nonceBase64;
  final String ciphertextBase64;

  Map<String, Object?> toJson() {
    return {
      'algorithm': algorithm,
      'nonce': nonceBase64,
      'ciphertext': ciphertextBase64,
    };
  }
}

class EncryptedVault {
  const EncryptedVault({
    required this.format,
    required this.version,
    required this.vaultId,
    required this.vaultName,
    required this.kdf,
    required this.wrappedKey,
    required this.payload,
  });

  factory EncryptedVault.fromJson(Map<String, Object?> json) {
    return EncryptedVault(
      format: json['format']! as String,
      version: json['version']! as int,
      vaultId: json['vaultId']! as String,
      vaultName: json['vaultName']! as String,
      kdf: KdfParameters.fromJson(json['kdf']! as Map<String, Object?>),
      wrappedKey: AeadPayload.fromJson(
        json['wrappedKey']! as Map<String, Object?>,
      ),
      payload: AeadPayload.fromJson(
        json['payload']! as Map<String, Object?>,
      ),
    );
  }

  static const currentFormat = 'mykeypocket-vault';
  static const currentVersion = 1;

  final String format;
  final int version;
  final String vaultId;
  final String vaultName;
  final KdfParameters kdf;

  /// The random DEK encrypted by a master-password-derived KEK.
  final AeadPayload wrappedKey;

  /// The serialized [VaultBody] encrypted by the random DEK.
  final AeadPayload payload;

  Map<String, Object?> toJson() {
    return {
      'format': format,
      'version': version,
      'vaultId': vaultId,
      'vaultName': vaultName,
      'kdf': kdf.toJson(),
      'wrappedKey': wrappedKey.toJson(),
      'payload': payload.toJson(),
    };
  }
}
