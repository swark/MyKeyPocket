import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/core/identifiers.dart';
import 'package:my_key_pocket/src/domain/models/password_generation_options.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class ItemFormPage extends StatefulWidget {
  const ItemFormPage({this.item, super.key});
  final VaultItem? item;
  @override
  State<ItemFormPage> createState() => _ItemFormPageState();
}

class _ItemFormPageState extends State<ItemFormPage> {
  late final List<TextEditingController> _fields;
  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _fields = [
      i?.title,
      i?.username,
      i?.password,
      i?.url,
      i?.notes,
      i?.tags.join(', ')
    ].map((text) => TextEditingController(text: text ?? '')).toList();
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.clear();
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    if (_fields[0].text.trim().isEmpty) {
      showVaultMessage(context, l10n.titleRequired);
      return;
    }
    final now = DateTime.now().toUtc();
    final item = VaultItem(
        id: widget.item?.id ?? newId(),
        type: VaultItemType.login,
        title: _fields[0].text.trim(),
        username: _fields[1].text,
        password: _fields[2].text,
        url: _fields[3].text,
        notes: _fields[4].text,
        tags: _fields[5]
            .text
            .split(',')
            .map((v) => v.trim())
            .where((v) => v.isNotEmpty)
            .toSet()
            .toList(),
        createdAt: widget.item?.createdAt ?? now,
        updatedAt: now);
    try {
      await controller.saveItem(item);
      if (mounted && controller.isUnlocked) Navigator.pop(context);
    } on Object catch (error) {
      if (mounted) showVaultError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    final labels = [
      l10n.title,
      l10n.username,
      l10n.password,
      l10n.url,
      l10n.notes,
      l10n.tagsCommaSeparated
    ];
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.item == null
              ? l10n.addPasswordItem
              : l10n.editPasswordItem)),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(padding: const EdgeInsets.all(24), children: [
          for (var index = 0; index < _fields.length; index++) ...[
            TextField(
                key: ValueKey('item-field-' + index.toString()),
                controller: _fields[index],
                enabled: !controller.busy,
                obscureText: index == 2,
                autocorrect: false,
                enableSuggestions: index != 2,
                maxLines: index == 4 ? 4 : 1,
                onChanged: (_) => controller.markInteraction(),
                decoration: InputDecoration(
                    labelText: labels[index],
                    suffixIcon: index == 2
                        ? IconButton(
                            tooltip: l10n.generatePassword,
                            onPressed: controller.busy
                                ? null
                                : () async {
                                    final password = await controller
                                        .dependencies.crypto
                                        .generatePassword(
                                            options:
                                                const PasswordGenerationOptions());
                                    if (mounted && controller.isUnlocked)
                                      _fields[2].text = password;
                                  },
                            icon: const Icon(Icons.auto_awesome))
                        : null)),
            const SizedBox(height: 16),
          ],
          FilledButton(
              key: const ValueKey('save-item'),
              onPressed: controller.busy ? null : _save,
              child: Text(l10n.saveEncryptedItem)),
          if (controller.busy) const LinearProgressIndicator(),
        ]),
      )),
    );
  }
}
