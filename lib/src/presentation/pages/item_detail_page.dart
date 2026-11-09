import 'dart:async';
import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/core/security_defaults.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class ItemDetailPage extends StatefulWidget {
  const ItemDetailPage({required this.itemId, super.key});
  final String itemId;
  @override
  State<ItemDetailPage> createState() => _ItemDetailPageState();
}

class _ItemDetailPageState extends State<ItemDetailPage> {
  bool _reveal = false;
  Future<void> _copy(String value) async {
    final controller = AppScope.of(context);
    try {
      await controller.dependencies.clipboards.copySecret(
          value: value, clearAfter: SecurityDefaults.clipboardClearDelay);
    } on Object catch (error) {
      if (mounted) showVaultError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final item =
        controller.items.where((v) => v.id == widget.itemId).firstOrNull;
    if (item == null) return const SizedBox.shrink();
    return Scaffold(
        appBar: AppBar(title: Text(item.title), actions: [
          IconButton(
              tooltip: 'Edit',
              onPressed: controller.busy
                  ? null
                  : () => Navigator.pushNamed(context, AppRoutes.editItem,
                      arguments: item),
              icon: const Icon(Icons.edit_outlined)),
        ]),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          ListTile(
              title: const Text('Username'),
              subtitle: Text(item.username),
              trailing: IconButton(
                  tooltip: 'Copy username',
                  onPressed: () => unawaited(_copy(item.username)),
                  icon: const Icon(Icons.copy))),
          ListTile(
              title: const Text('Password'),
              subtitle: Text(_reveal ? item.password : '••••••••••••'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: _reveal ? 'Hide password' : 'Show password',
                    onPressed: () => setState(() => _reveal = !_reveal),
                    icon: Icon(
                        _reveal ? Icons.visibility_off : Icons.visibility)),
                IconButton(
                    tooltip: 'Copy password',
                    onPressed: () => unawaited(_copy(item.password)),
                    icon: const Icon(Icons.copy)),
              ])),
          ListTile(title: const Text('URL'), subtitle: Text(item.url)),
          ListTile(title: const Text('Notes'), subtitle: Text(item.notes)),
          ListTile(
              title: const Text('Tags'), subtitle: Text(item.tags.join(', '))),
          TextButton(
              onPressed: controller.busy
                  ? null
                  : () async {
                      final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                                  title: const Text('Permanently delete item?'),
                                  content: const Text(
                                      'There is no trash or undo. Older exported backups may still contain it.'),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel')),
                                    FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Delete')),
                                  ]));
                      if (confirmed != true ||
                          !context.mounted ||
                          !controller.isUnlocked) return;
                      try {
                        await controller.deleteItem(item.id);
                        if (context.mounted && controller.isUnlocked)
                          Navigator.pop(context);
                      } on Object catch (error) {
                        if (context.mounted) showVaultError(context, error);
                      }
                    },
              child: const Text('Delete item')),
        ]));
  }
}
