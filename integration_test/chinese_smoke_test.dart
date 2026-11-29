import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_key_pocket/src/app/my_key_pocket_app.dart';
import 'package:my_key_pocket/src/infrastructure/storage/local_storage_adapter.dart';
import '../test/support/test_vault.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'Traditional Chinese encrypted backup restores after switching to English',
      (tester) async {
    tester.binding.platformDispatcher.localesTestValue = [
      const Locale('zh', 'TW')
    ];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    final files = MemoryVaultFiles();
    final controller = await testController(files: files);
    await tester.pumpWidget(MyKeyPocketApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('建立新的密碼庫'));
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
    expect(find.text('我的密碼庫'), findsOneWidget);

    await tester.tap(find.text('新增項目'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('item-field-0')), '測試帳號 / Original title');
    await tester.enterText(
        find.byKey(const ValueKey('item-field-1')), 'poc@example.test');
    await tester.enterText(
        find.byKey(const ValueKey('item-field-2')), 'test-only 密碼 value');
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('save-item')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await waitUntil(tester, () => controller.items.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('測試帳號 / Original title'), findsOneWidget);

    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-backup')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('reauth-password')), testPassword);
    await tester.tap(find.text('繼續'));
    await waitUntil(tester, () => files.bytes != null);
    await tester.pumpAndSettle();
    expect(files.bytes, isNotNull);
    final encrypted = utf8.decode(files.bytes!);
    expect((jsonDecode(encrypted) as Map<String, Object?>)['vaultName'],
        'My Vault');
    expect(encrypted, isNot(contains('test-only 密碼 value')));
    expect(encrypted, isNot(contains('poc@example.test')));

    await controller.deleteItem(controller.items.single.id);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-backup')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('選擇檔案'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('reauth-password')), testPassword);
    await tester.tap(find.text('繼續'));
    await waitUntil(tester, () => controller.items.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('測試帳號 / Original title'), findsOneWidget);

    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    await tester.pumpAndSettle();
    expect(find.text('My Vault'), findsOneWidget);

    final directory =
        (controller.dependencies.storage as LocalStorageAdapter).directory;
    await tester.pumpWidget(const SizedBox.shrink());
    final restarted = await testController(directory: directory);
    await tester.pumpWidget(MyKeyPocketApp(controller: restarted));
    await tester.pumpAndSettle();
    expect(find.text('Unlock vault'), findsOneWidget);
    expect(find.text('測試帳號 / Original title'), findsNothing);
    await tester.enterText(
        find.byKey(const ValueKey('unlock-password')), testPassword);
    await tester.tap(find.byKey(const ValueKey('unlock-vault')));
    await waitUntil(tester, () => restarted.isUnlocked);
    await tester.pumpAndSettle();
    expect(find.text('測試帳號 / Original title'), findsOneWidget);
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
