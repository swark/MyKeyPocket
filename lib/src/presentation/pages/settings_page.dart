import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  Future<void> _export(BuildContext context) async {
    final controller = AppScope.of(context);
    final password = await requestPassword(context, 'Verify before exporting');
    if (password == null || !context.mounted || !controller.isUnlocked) return;
    try {
      final completed = await controller.export(password);
      if (completed && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Encrypted file exported. Check Files for cloud upload status.')));
      }
    } on Object catch (error) {
      if (context.mounted) showVaultError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                    'Back up an encrypted .mkpvault file to iCloud Drive or Google Drive through Files. To use Google Drive, install it, sign in, and enable it in Files → Browse → Edit.'))),
        ListTile(
            key: const ValueKey('export-backup'),
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('Export encrypted backup'),
            subtitle: const Text(
                'Master password required · choose a destination in Files'),
            onTap: controller.busy ? null : () => _export(context)),
        ListTile(
            key: const ValueKey('restore-backup'),
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Restore encrypted backup'),
            subtitle: const Text(
                'Replaces this device’s vault after successful decryption'),
            onTap: controller.busy ? null : () => importBackup(context)),
        if (controller.busy) const LinearProgressIndicator(),
        const Divider(),
        ListTile(
            leading: const Icon(Icons.password),
            title: const Text('Change master password'),
            onTap: controller.busy
                ? null
                : () => Navigator.pushNamed(context, AppRoutes.changePassword)),
        const ListTile(
            leading: Icon(Icons.timer_outlined),
            title: Text('Auto-lock'),
            subtitle: Text('1 minute')),
        const ListTile(
            leading: Icon(Icons.content_paste_off_outlined),
            title: Text('Clear clipboard'),
            subtitle: Text('30 seconds if unchanged')),
        const ListTile(
            leading: Icon(Icons.fingerprint),
            title: Text('Face ID / fingerprint'),
            subtitle: Text('Not enabled in this POC')),
        const Divider(),
        const ListTile(
            title: Text('Local encryption'),
            subtitle: Text(
                'No backend. Your master password is never saved. Keep the password together with a separate backup plan.')),
      ]),
    );
  }
}
