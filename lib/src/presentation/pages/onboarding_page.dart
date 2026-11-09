import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: ListView(padding: const EdgeInsets.all(24), children: [
        const Icon(Icons.key, size: 72),
        const SizedBox(height: 24),
        Text('MyKeyPocket',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 16),
        const Text(
            'Your passwords, encrypted on this device. No account, no backend, and no master-password recovery.',
            textAlign: TextAlign.center),
        const SizedBox(height: 24),
        const Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                    'Keep your master password safe. An encrypted backup cannot be opened without it.'))),
        const SizedBox(height: 24),
        FilledButton(
            key: const ValueKey('create-vault-button'),
            onPressed: controller.busy
                ? null
                : () => Navigator.pushNamed(context, AppRoutes.createVault),
            child: const Text('Create a new vault')),
        const SizedBox(height: 12),
        OutlinedButton(
            key: const ValueKey('import-vault-button'),
            onPressed: controller.busy ? null : () => importBackup(context),
            child: const Text('Restore encrypted backup')),
        const SizedBox(height: 16),
        const Text(
            'Backups use .mkpvault files. Choose iCloud Drive or an enabled Google Drive location in Files.'),
        if (controller.busy) const LinearProgressIndicator(),
      ]),
    ))));
  }
}
