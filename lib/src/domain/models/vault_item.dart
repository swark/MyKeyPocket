enum VaultItemType {
  login;

  static VaultItemType fromJson(String value) {
    return switch (value) {
      'login' => VaultItemType.login,
      _ => throw FormatException('Unsupported vault item type: $value'),
    };
  }
}

class VaultItem {
  VaultItem({
    required this.id,
    required this.type,
    required this.title,
    required this.username,
    required this.password,
    required this.url,
    required this.notes,
    required List<String> tags,
    required this.createdAt,
    required this.updatedAt,
  }) : tags = List.unmodifiable(tags);

  factory VaultItem.fromJson(Map<String, Object?> json) {
    return VaultItem(
      id: json['id']! as String,
      type: VaultItemType.fromJson(json['type']! as String),
      title: json['title']! as String,
      username: json['username']! as String,
      password: json['password']! as String,
      url: json['url']! as String,
      notes: json['notes']! as String,
      tags: (json['tags']! as List<Object?>).cast<String>(),
      createdAt: DateTime.parse(json['createdAt']! as String).toUtc(),
      updatedAt: DateTime.parse(json['updatedAt']! as String).toUtc(),
    );
  }

  final String id;
  final VaultItemType type;
  final String title;
  final String username;
  final String password;
  final String url;
  final String notes;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;

  VaultItem copyWith({
    String? title,
    String? username,
    String? password,
    String? url,
    String? notes,
    List<String>? tags,
    DateTime? updatedAt,
  }) {
    return VaultItem(
      id: id,
      type: type,
      title: title ?? this.title,
      username: username ?? this.username,
      password: password ?? this.password,
      url: url ?? this.url,
      notes: notes ?? this.notes,
      tags: List.unmodifiable(tags ?? this.tags),
      createdAt: createdAt,
      updatedAt: (updatedAt ?? this.updatedAt).toUtc(),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'type': type.name,
      'title': title,
      'username': username,
      'password': password,
      'url': url,
      'notes': notes,
      'tags': tags,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }
}
