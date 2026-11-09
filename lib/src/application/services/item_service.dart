import 'package:my_key_pocket/src/domain/models/vault_body.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';

class ItemService {
  const ItemService();

  VaultBody add(VaultBody body, VaultItem item) {
    if (body.items.any((existing) => existing.id == item.id)) {
      throw StateError('An item with id ${item.id} already exists.');
    }
    return body.copyWith(items: [...body.items, item]);
  }

  VaultBody update(VaultBody body, VaultItem item) {
    final index = body.items.indexWhere((existing) => existing.id == item.id);
    if (index < 0) {
      throw StateError('No item with id ${item.id} exists.');
    }
    final updated = [...body.items]..[index] = item;
    return body.copyWith(items: updated);
  }

  VaultBody delete(VaultBody body, String itemId) {
    return body.copyWith(
      items: body.items.where((item) => item.id != itemId).toList(),
    );
  }

  List<VaultItem> search(VaultBody body, String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return body.items;
    }

    return body.items.where((item) {
      return item.title.toLowerCase().contains(normalized) ||
          item.username.toLowerCase().contains(normalized) ||
          item.url.toLowerCase().contains(normalized) ||
          item.tags.any((tag) => tag.toLowerCase().contains(normalized));
    }).toList(growable: false);
  }
}
