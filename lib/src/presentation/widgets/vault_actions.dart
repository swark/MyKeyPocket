import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/core/app_exception.dart';

void showVaultError(BuildContext context, Object error) {
  final message = switch (error) {
    final AppException e => e.message,
    final ArgumentError e => e.message?.toString() ?? 'Invalid input.',
    PlatformException _ =>
      'The file operation could not be completed. Please try again.',
    _ => 'Unable to complete this operation. Please try again.',
  };
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<String?> requestPassword(BuildContext context, String title) async {
  final input = TextEditingController();
  try {
    return await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(title),
              content: TextField(
                  key: const ValueKey('reauth-password'),
                  controller: input,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration:
                      const InputDecoration(labelText: 'Master password')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, input.text),
                    child: const Text('Continue')),
              ],
            ));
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
          builder: (context) => AlertDialog(
                title: const Text('Replace active vault?'),
                content: const Text(
                    'Import replaces this device\'s vault. Export a backup first if needed. The existing vault is kept if authentication or import fails.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Choose file')),
                ],
              ));
      if (confirmed != true || !context.mounted) return;
    }
    final candidate = await controller.pickImport();
    if (candidate == null || !context.mounted) return;
    final password = await requestPassword(context, 'Unlock backup');
    if (password == null || !context.mounted) return;
    await controller.import(candidate, password);
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Encrypted backup restored.')));
    }
  } on Object catch (error) {
    if (context.mounted) showVaultError(context, error);
  }
}
