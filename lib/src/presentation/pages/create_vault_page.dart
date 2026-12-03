import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class CreateVaultPage extends StatefulWidget {
  const CreateVaultPage({super.key});
  @override
  State<CreateVaultPage> createState() => _CreateVaultPageState();
}

class _CreateVaultPageState extends State<CreateVaultPage> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _understands = false;
  @override
  void dispose() {
    _password.clear();
    _confirmation.clear();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    if (_password.text != _confirmation.text) {
      showVaultMessage(context, l10n.masterPasswordsMismatch);
      return;
    }
    try {
      await controller.create(_password.text);
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on Object catch (error) {
      if (mounted) {
        showVaultError(context, error);
        // An encrypted vault committed during a lock remains available to unlock.
        if (controller.hasVault)
          Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } finally {
      if (mounted) {
        _password.clear();
        _confirmation.clear();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.createVault)),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(padding: const EdgeInsets.all(24), children: [
          TextField(
              key: const ValueKey('master-password'),
              controller: _password,
              enabled: !controller.busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                  labelText: l10n.masterPassword,
                  helperMaxLines: 4,
                  helperText: l10n.masterPasswordHint)),
          const SizedBox(height: 16),
          TextField(
              key: const ValueKey('confirm-password'),
              controller: _confirmation,
              enabled: !controller.busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration:
                  InputDecoration(labelText: l10n.confirmMasterPassword)),
          const SizedBox(height: 16),
          CheckboxListTile(
              key: const ValueKey('no-recovery-confirmation'),
              value: _understands,
              onChanged: controller.busy
                  ? null
                  : (value) => setState(() => _understands = value ?? false),
              title: Text(l10n.noRecoveryAcknowledgement)),
          const SizedBox(height: 16),
          FilledButton(
              key: const ValueKey('create-encrypted-vault'),
              onPressed: _understands && !controller.busy ? _create : null,
              child: Text(l10n.createEncryptedVault)),
          if (controller.busy)
            Padding(
                padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
        ]),
      )),
    );
  }
}
