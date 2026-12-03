import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _fields = List.generate(3, (_) => TextEditingController());
  @override
  void dispose() {
    for (final field in _fields) {
      field.clear();
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _change() async {
    final l10n = AppLocalizations.of(context);
    if (_fields[1].text != _fields[2].text) {
      showVaultMessage(context, l10n.newMasterPasswordsMismatch);
      return;
    }
    final controller = AppScope.of(context);
    try {
      await controller.changePassword(_fields[0].text, _fields[1].text);
    } on Object catch (error) {
      if (mounted) showVaultError(context, error);
    } finally {
      if (mounted) {
        for (final field in _fields) {
          field.clear();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    final labels = [
      l10n.currentMasterPassword,
      l10n.newMasterPassword,
      l10n.confirmNewMasterPassword
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.changeMasterPassword)),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        for (var i = 0; i < 3; i++) ...[
          TextField(
              controller: _fields[i],
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !controller.busy,
              decoration: InputDecoration(
                  labelText: labels[i],
                  helperMaxLines: 4,
                  helperText: i == 1 ? l10n.masterPasswordHint : null)),
          const SizedBox(height: 16),
        ],
        Text(l10n.oldBackupsWarning),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: controller.busy ? null : _change,
            child: Text(l10n.changeAndLock)),
        if (controller.busy) const LinearProgressIndicator(),
      ]),
    );
  }
}
