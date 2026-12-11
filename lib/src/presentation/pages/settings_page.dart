import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  Future<void> _export(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    final controller = AppScope.of(context);
    final password = await requestPassword(context, l10n.verifyBeforeExport);
    if (password == null || !context.mounted || !controller.isUnlocked) return;
    try {
      final completed = await controller.export(password);
      if (completed && context.mounted) {
        showVaultMessage(context,
            isAndroid ? l10n.androidExportComplete : l10n.exportComplete);
      }
    } on Object catch (error) {
      if (context.mounted) showVaultError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    final controller = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(isAndroid
                    ? l10n.androidBackupInstructions
                    : l10n.cloudBackupInstructions))),
        ListTile(
            key: const ValueKey('export-backup'),
            leading: const Icon(Icons.file_upload_outlined),
            title: Text(l10n.exportEncryptedBackup),
            subtitle: Text(isAndroid
                ? l10n.androidExportPasswordHint
                : l10n.exportPasswordHint),
            onTap: controller.busy ? null : () => _export(context)),
        ListTile(
            key: const ValueKey('restore-backup'),
            leading: const Icon(Icons.file_download_outlined),
            title: Text(l10n.restoreEncryptedBackup),
            subtitle: Text(l10n.restoreReplacementHint),
            onTap: controller.busy ? null : () => importBackup(context)),
        if (controller.busy) const LinearProgressIndicator(),
        const Divider(),
        ListTile(
            leading: const Icon(Icons.password),
            title: Text(l10n.changeMasterPassword),
            onTap: controller.busy
                ? null
                : () => Navigator.pushNamed(context, AppRoutes.changePassword)),
        ListTile(
            leading: Icon(Icons.timer_outlined),
            title: Text(l10n.autoLock),
            subtitle: Text(l10n.oneMinute)),
        ListTile(
            leading: Icon(Icons.content_paste_off_outlined),
            title: Text(l10n.clearClipboard),
            subtitle: Text(isAndroid
                ? l10n.androidClipboardTimeout
                : l10n.clipboardTimeout)),
        ListTile(
            leading: Icon(Icons.fingerprint),
            title: Text(l10n.biometricUnlock),
            subtitle: Text(l10n.notEnabledInPoc)),
        const Divider(),
        ListTile(
            title: Text(l10n.localEncryption),
            subtitle: Text(l10n.localEncryptionDescription)),
      ]),
    );
  }
}
