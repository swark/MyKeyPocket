import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';

void showVaultMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

void showVaultError(BuildContext context, Object error) {
  final l10n = AppLocalizations.of(context);
  // Present localized messages rather than raw platform or exception details.
  final message = switch (error) {
    VaultNotFoundException _ => l10n.vaultNotFoundError,
    VaultOperationLockedException _ => l10n.vaultOperationLockedError,
    InvalidVaultException _ => l10n.invalidVaultError,
    final UnsupportedVaultVersionException e =>
      l10n.unsupportedVaultVersionError(e.version),
    MasterPasswordPolicyException _ => l10n.masterPasswordPolicyError,
    FeatureNotReadyException _ => l10n.featureNotReadyError,
    ArgumentError _ => l10n.invalidInputError,
    PlatformException _ => l10n.fileOperationError,
    _ => l10n.operationError,
  };
  showVaultMessage(context, message);
}

Future<String?> requestPassword(BuildContext context, String title) async {
  final input = TextEditingController();
  try {
    return await showDialog<String>(
        context: context,
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          return AlertDialog(
            title: Text(title),
            content: TextField(
                key: const ValueKey('reauth-password'),
                controller: input,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.masterPassword)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel)),
              FilledButton(
                  onPressed: () => Navigator.pop(context, input.text),
                  child: Text(l10n.continueAction)),
            ],
          );
        });
  } finally {
    input.clear();
    // Dialog route exit animations may still reference its controller.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    input.dispose();
  }
}

Future<void> importBackup(BuildContext context) async {
  final controller = AppScope.of(context);
  try {
    if (controller.hasVault) {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) {
            final l10n = AppLocalizations.of(context);
            return AlertDialog(
              title: Text(l10n.replaceVaultQuestion),
              content: Text(l10n.replaceVaultWarning),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l10n.cancel)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.chooseFile)),
              ],
            );
          });
      if (confirmed != true || !context.mounted) return;
    }
    final candidate = await controller.pickImport();
    if (candidate == null || !context.mounted) return;
    final password = await requestPassword(
        context, AppLocalizations.of(context).unlockBackup);
    if (password == null || !context.mounted) return;
    await controller.import(candidate, password);
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      showVaultMessage(context, AppLocalizations.of(context).backupRestored);
    }
  } on Object catch (error) {
    if (context.mounted) showVaultError(context, error);
  }
}
