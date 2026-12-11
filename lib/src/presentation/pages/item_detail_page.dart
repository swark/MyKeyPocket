import 'dart:async';
import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/core/security_defaults.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';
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
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    final item =
        controller.items.where((v) => v.id == widget.itemId).firstOrNull;
    if (item == null) return const SizedBox.shrink();
    return Scaffold(
        appBar: AppBar(title: Text(item.title), actions: [
          IconButton(
              tooltip: l10n.edit,
              onPressed: controller.busy
                  ? null
                  : () => Navigator.pushNamed(context, AppRoutes.editItem,
                      arguments: item),
              icon: const Icon(Icons.edit_outlined)),
        ]),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          ListTile(
              title: Text(l10n.username),
              subtitle: Text(item.username),
              trailing: IconButton(
                  tooltip: l10n.copyUsername,
                  onPressed: () => unawaited(_copy(item.username)),
                  icon: const Icon(Icons.copy))),
          ListTile(
              title: Text(l10n.password),
              subtitle: Text(_reveal ? item.password : '••••••••••••'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: _reveal ? l10n.hidePassword : l10n.showPassword,
                    onPressed: () => setState(() => _reveal = !_reveal),
                    icon: Icon(
                        _reveal ? Icons.visibility_off : Icons.visibility)),
                IconButton(
                    tooltip: l10n.copyPassword,
                    onPressed: () => unawaited(_copy(item.password)),
                    icon: const Icon(Icons.copy)),
              ])),
          ListTile(title: Text(l10n.url), subtitle: Text(item.url)),
          ListTile(title: Text(l10n.notes), subtitle: Text(item.notes)),
          ListTile(
              title: Text(l10n.tags), subtitle: Text(item.tags.join(', '))),
          TextButton(
              onPressed: controller.busy
                  ? null
                  : () async {
                      final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                                  title: Text(l10n.deleteItemQuestion),
                                  content: Text(l10n.deleteItemWarning),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: Text(l10n.cancel)),
                                    FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: Text(l10n.delete)),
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
              child: Text(l10n.deleteItem)),
        ]));
  }
}
