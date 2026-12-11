import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_key_pocket/src/app/my_key_pocket_app.dart';
import '../support/test_vault.dart';

void main() {
  testWidgets('onboarding opens the create-vault form with no recovery warning',
      (tester) async {
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final controller = await tester.runAsync(() => testController());
    await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
    await tester.pumpAndSettle();
    expect(find.text('MyKeyPocket'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Create a new vault'), 200);
    await tester.tap(find.text('Create a new vault'));
    await tester.pumpAndSettle();
    expect(find.text('Create vault'), findsOneWidget);
    expect(find.text('Master password'), findsOneWidget);
    final create = tester.widget<FilledButton>(
        find.byKey(const ValueKey('create-encrypted-vault')));
    expect(create.onPressed, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('locking from a nested page removes access to vault content',
      (tester) async {
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final controller = await tester.runAsync(() async {
      final value = await testController();
      await value.create(testPassword);
      return value;
    });
    await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
    await tester.pumpAndSettle();
    expect(find.text('My Vault'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Export encrypted backup'), findsOneWidget);
    controller.lock();
    await tester.pumpAndSettle();
    expect(find.text('Unlock vault'), findsOneWidget);
    expect(find.text('Export encrypted backup'), findsNothing);
    expect(find.text('My Vault'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
