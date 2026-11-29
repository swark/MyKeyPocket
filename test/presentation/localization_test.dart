import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_key_pocket/src/app/my_key_pocket_app.dart';
import 'package:my_key_pocket/src/core/app_exception.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';
import 'package:my_key_pocket/src/presentation/widgets/vault_actions.dart';
import '../support/test_vault.dart';

void useLocales(WidgetTester tester, List<Locale> locales) {
  tester.binding.platformDispatcher.localesTestValue = locales;
  addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
}

void main() {
  for (final locale in [
    const Locale('zh', 'TW'),
    const Locale('zh', 'HK'),
    const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ]) {
    testWidgets('$locale resolves to Traditional Chinese, including controls',
        (tester) async {
      useLocales(tester, [locale]);
      final controller = await tester.runAsync(() => testController());
      await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
      await tester.pumpAndSettle();
      expect(find.text('建立新的密碼庫'), findsOneWidget);
      final context = tester.element(find.text('建立新的密碼庫'));
      expect(Localizations.localeOf(context).scriptCode, 'Hant');
      expect(MaterialLocalizations.of(context).cancelButtonLabel, '取消');
      await tester.tap(find.byKey(const ValueKey('create-vault-button')));
      await tester.pumpAndSettle();
      expect(find.text('主密碼'), findsOneWidget);
      expect(find.text('我了解主密碼遺失後無法復原。'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('unsupported locales fall back to English', (tester) async {
    useLocales(tester, [const Locale('fr', 'FR')]);
    final controller = await tester.runAsync(() => testController());
    await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
    await tester.pumpAndSettle();
    expect(find.text('Create a new vault'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('uses a supported language later in the preference list',
      (tester) async {
    useLocales(tester, [const Locale('fr'), const Locale('zh', 'TW')]);
    final controller = await tester.runAsync(() => testController());
    await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
    await tester.pumpAndSettle();
    expect(find.text('建立新的密碼庫'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Chinese forms show mismatch and password policy messages',
      (tester) async {
    useLocales(tester, [const Locale('zh', 'TW')]);
    final controller = await tester.runAsync(() => testController());
    await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('create-vault-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('master-password')), 'short');
    await tester.enterText(
        find.byKey(const ValueKey('confirm-password')), 'other');
    await tester.tap(find.byKey(const ValueKey('no-recovery-confirmation')));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('create-encrypted-vault')));
    await tester.tap(find.byKey(const ValueKey('create-encrypted-vault')));
    await tester.pumpAndSettle();
    expect(find.text('兩次輸入的主密碼不一致。'), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.text('建立密碼庫')))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('confirm-password')), 'short');
    await tester.tap(find.byKey(const ValueKey('create-encrypted-vault')));
    await tester.pumpAndSettle();
    expect(find.textContaining('主密碼至少需有 12 個字元'), findsOneWidget);
    expect(controller.hasVault, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Chinese item, backup and change-password dialogs; live language change',
      (tester) async {
    useLocales(tester, [const Locale('zh', 'TW')]);
    final files = MemoryVaultFiles();
    const originalTitle = 'Original title / 使用者自訂標題';
    final controller = await tester.runAsync(() async {
      final value = await testController(files: files);
      await value.create(testPassword);
      final now = DateTime.utc(2026, 11, 29);
      await value.saveItem(VaultItem(
          id: 'locale-fixture',
          type: VaultItemType.login,
          title: originalTitle,
          username: 'original@example.test',
          password: 'test-only 密碼',
          url: '',
          notes: 'Original notes / 自訂備註',
          tags: [],
          createdAt: now,
          updatedAt: now));
      return value;
    });
    await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
    await tester.pumpAndSettle();
    expect(find.text('我的密碼庫'), findsOneWidget);
    await tester.tap(find.text(originalTitle));
    await tester.pumpAndSettle();
    expect(find.byTooltip('複製密碼'), findsOneWidget);
    expect(find.text('Original notes / 自訂備註'), findsOneWidget);
    await tester.ensureVisible(find.text('刪除項目'));
    await tester.tap(find.text('刪除項目'));
    await tester.pumpAndSettle();
    expect(find.text('確定要永久刪除此項目？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-backup')));
    await tester.pumpAndSettle();
    expect(find.text('匯出前驗證'), findsOneWidget);
    expect(find.text('主密碼'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-backup')));
    await tester.pumpAndSettle();
    expect(find.text('取代目前的密碼庫？'), findsOneWidget);
    expect(find.text('選擇檔案'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('變更主密碼'));
    await tester.tap(find.text('變更主密碼'));
    await tester.pumpAndSettle();
    expect(find.text('目前的主密碼'), findsOneWidget);
    expect(find.text('確認新的主密碼'), findsOneWidget);
    tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
    await tester.pumpAndSettle();
    expect(find.text('Current master password'), findsOneWidget);
    expect(controller.items.single.title, originalTitle);
    expect(controller.items.single.password, 'test-only 密碼');
    final saved =
        await tester.runAsync(controller.dependencies.storage.readActiveVault);
    expect(saved!.vaultName, 'My Vault');
    expect(files.exports, 0);
    controller.lock();
    await tester.pumpAndSettle();
    expect(find.text('Unlock vault'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('file and format errors are localized without raw details',
      (tester) async {
    useLocales(tester, [const Locale('zh', 'TW')]);
    final controller = await tester.runAsync(() => testController());
    await tester.pumpWidget(MyKeyPocketApp(controller: controller!));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('建立新的密碼庫'));
    final failures = <Object, String>{
      const InvalidVaultException(): '無法解鎖密碼庫。主密碼可能不正確，或檔案已損毀。',
      const UnsupportedVaultVersionException(99): '不支援密碼庫格式版本 99。',
      PlatformException(code: 'test', message: 'raw-private-path'):
          '無法完成檔案操作，請再試一次。',
    };
    for (final entry in failures.entries) {
      showVaultError(context, entry.key);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.textContaining('raw-private-path'), findsNothing);
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('bootstrap failure and retry are localized', (tester) async {
    useLocales(tester, [const Locale('zh', 'TW')]);
    const channel = MethodChannel('dev.mykeypocket/vault_files');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel, (_) async => throw PlatformException(code: 'unavailable'));
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MyKeyPocketApp());
    await tester.pumpAndSettle();
    expect(find.text('無法開啟本機加密儲存空間。'), findsOneWidget);
    expect(find.text('重試'), findsOneWidget);
    await tester.tap(find.text('重試'));
    await tester.pumpAndSettle();
    expect(find.text('重試'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
