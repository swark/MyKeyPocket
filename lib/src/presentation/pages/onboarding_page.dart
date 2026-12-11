import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = AppScope.of(context);
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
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
        Text(l10n.onboardingDescription, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(l10n.masterPasswordWarning))),
        const SizedBox(height: 24),
        FilledButton(
            key: const ValueKey('create-vault-button'),
            onPressed: controller.busy
                ? null
                : () => Navigator.pushNamed(context, AppRoutes.createVault),
            child: Text(l10n.createNewVault)),
        const SizedBox(height: 12),
        OutlinedButton(
            key: const ValueKey('import-vault-button'),
            onPressed: controller.busy ? null : () => importBackup(context),
            child: Text(l10n.restoreEncryptedBackup)),
        const SizedBox(height: 16),
        Text(isAndroid
            ? l10n.androidBackupLocationHint
            : l10n.backupLocationHint),
        if (controller.busy) const LinearProgressIndicator(),
      ]),
    ))));
  }
}
