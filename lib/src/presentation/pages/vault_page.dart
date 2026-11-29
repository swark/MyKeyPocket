import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';

class VaultPage extends StatefulWidget {
  const VaultPage({super.key});
  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    final items = controller.dependencies.items
        .search(controller.dependencies.lock.body, _query);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myVault), actions: [
        IconButton(
            tooltip: l10n.settings,
            onPressed: controller.busy
                ? null
                : () => Navigator.pushNamed(context, AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined)),
        IconButton(
            tooltip: l10n.lockNow,
            onPressed: controller.lock,
            icon: const Icon(Icons.lock_outline)),
      ]),
      body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            SearchBar(
                hintText: l10n.searchHint,
                leading: const Icon(Icons.search),
                onChanged: (value) {
                  controller.markInteraction();
                  setState(() => _query = value);
                }),
            const SizedBox(height: 16),
            if (controller.busy) const LinearProgressIndicator(),
            Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                            _query.isEmpty ? l10n.noItems : l10n.noMatches))
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return ListTile(
                              title: Text(item.title),
                              subtitle: Text(item.username),
                              leading: const Icon(Icons.key_outlined),
                              onTap: () => Navigator.pushNamed(
                                  context, AppRoutes.item,
                                  arguments: item.id));
                        })),
          ])),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: controller.busy
              ? null
              : () => Navigator.pushNamed(context, AppRoutes.editItem),
          icon: const Icon(Icons.add),
          label: Text(l10n.addItem)),
    );
  }
}
