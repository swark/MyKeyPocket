import 'package:flutter/widgets.dart';
import 'package:my_key_pocket/src/app/vault_controller.dart';

class AppScope extends InheritedNotifier<VaultController> {
  const AppScope(
      {required VaultController controller, required super.child, super.key})
      : super(notifier: controller);
  static VaultController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
