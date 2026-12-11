import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_key_pocket/src/app/my_key_pocket_app.dart';
import 'package:my_key_pocket/src/infrastructure/storage/local_storage_adapter.dart';
import '../test/presentation/app_smoke_test.dart' as app_smoke;
import '../test/support/test_vault.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  app_smoke.main();

  testWidgets(
      'encrypted vault creation, backup, restore, and restart on iPhone',
      (tester) async {
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final files = MemoryVaultFiles();
    final controller = await testController(files: files);
    await tester.pumpWidget(MyKeyPocketApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create a new vault'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('master-password')), testPassword);
    await tester.enterText(
        find.byKey(const ValueKey('confirm-password')), testPassword);
    await tester.tap(find.byKey(const ValueKey('no-recovery-confirmation')));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('create-encrypted-vault')));
    await tester.tap(find.byKey(const ValueKey('create-encrypted-vault')));
    await waitUntil(tester, () => controller.isUnlocked);
    await tester.pumpAndSettle();
    expect(find.text('My Vault'), findsOneWidget);

    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('item-field-0')), 'POC fixture account');
    await tester.enterText(
        find.byKey(const ValueKey('item-field-1')), 'poc@example.test');
    await tester.enterText(
        find.byKey(const ValueKey('item-field-2')), 'test-only-entry-password');
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('save-item')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await waitUntil(tester, () => controller.items.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('POC fixture account'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-backup')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('reauth-password')), testPassword);
    await tester.tap(find.text('Continue'));
    await waitUntil(tester, () => files.bytes != null);
    await tester.pumpAndSettle();
    expect(files.bytes, isNotNull);
    final encrypted = utf8.decode(files.bytes!);
    expect(encrypted, isNot(contains('test-only-entry-password')));
    expect(encrypted, isNot(contains('poc@example.test')));

    await controller.deleteItem(controller.items.single.id);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-backup')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('reauth-password')), testPassword);
    await tester.tap(find.text('Continue'));
    await waitUntil(tester, () => controller.items.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('POC fixture account'), findsOneWidget);

    final directory =
        (controller.dependencies.storage as LocalStorageAdapter).directory;
    await tester.pumpWidget(const SizedBox.shrink());
    final restarted = await testController(directory: directory);
    await tester.pumpWidget(MyKeyPocketApp(controller: restarted));
    await tester.pumpAndSettle();
    expect(find.text('Unlock vault'), findsOneWidget);
    expect(find.text('POC fixture account'), findsNothing);
    await tester.enterText(
        find.byKey(const ValueKey('unlock-password')), testPassword);
    await tester.tap(find.byKey(const ValueKey('unlock-vault')));
    await waitUntil(tester, () => restarted.isUnlocked);
    await tester.pumpAndSettle();
    expect(find.text('POC fixture account'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> waitUntil(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 300 && !condition(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(condition(), isTrue,
      reason: 'The encrypted operation did not complete.');
}
