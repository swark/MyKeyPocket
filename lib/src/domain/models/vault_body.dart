import 'package:my_key_pocket/src/domain/models/vault_item.dart';

class VaultBody {
  VaultBody({required List<VaultItem> items})
      : items = List.unmodifiable(items);

  factory VaultBody.empty() => VaultBody(items: const []);

  factory VaultBody.fromJson(Map<String, Object?> json) {
    final rawItems = json['items']! as List<Object?>;
    return VaultBody(
      items: List.unmodifiable(
        rawItems.map(
          (item) => VaultItem.fromJson(item! as Map<String, Object?>),
        ),
      ),
    );
  }

  final List<VaultItem> items;

  VaultBody copyWith({List<VaultItem>? items}) {
    return VaultBody(items: List.unmodifiable(items ?? this.items));
  }

  Map<String, Object?> toJson() {
    return {
      'items': items.map((item) => item.toJson()).toList(growable: false),
    };
  }
}
