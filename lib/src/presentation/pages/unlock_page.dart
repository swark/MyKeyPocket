import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class UnlockPage extends StatefulWidget {
  const UnlockPage({super.key});
  @override
  State<UnlockPage> createState() => _UnlockPageState();
}

class _UnlockPageState extends State<UnlockPage> {
  final _password = TextEditingController();
  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final controller = AppScope.of(context);
    try {
      await controller.unlock(_password.text);
    } on Object catch (error) {
      if (mounted) showVaultError(context, error);
    } finally {
      if (mounted) _password.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Unlock vault')),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const Icon(Icons.lock_outline, size: 64),
          const SizedBox(height: 24),
          TextField(
              key: const ValueKey('unlock-password'),
              controller: _password,
              enabled: !controller.busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Master password')),
          const SizedBox(height: 16),
          FilledButton(
              key: const ValueKey('unlock-vault'),
              onPressed: controller.busy ? null : _unlock,
              child: const Text('Unlock')),
          TextButton(
              onPressed: controller.busy ? null : () => importBackup(context),
              child: const Text('Restore another encrypted backup')),
          if (controller.busy) const LinearProgressIndicator(),
        ]),
      )),
    );
  }
}
