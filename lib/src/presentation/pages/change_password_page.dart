import 'package:flutter/material.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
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
    if (_fields[1].text != _fields[2].text) {
      showVaultError(
          context, ArgumentError('New master passwords do not match.'));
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
    final controller = AppScope.of(context);
    const labels = [
      'Current master password',
      'New master password',
      'Confirm new master password'
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Change master password')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        for (var i = 0; i < 3; i++) ...[
          TextField(
              controller: _fields[i],
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !controller.busy,
              decoration: InputDecoration(labelText: labels[i])),
          const SizedBox(height: 16),
        ],
        const Text(
            'Existing exported backups keep their previous password. Export a new backup after this change.'),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: controller.busy ? null : _change,
            child: const Text('Change and lock vault')),
        if (controller.busy) const LinearProgressIndicator(),
      ]),
    );
  }
}
