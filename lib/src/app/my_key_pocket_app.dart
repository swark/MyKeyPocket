import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:my_key_pocket/src/app/app_dependencies.dart';
import 'package:my_key_pocket/src/app/app_routes.dart';
import 'package:my_key_pocket/src/app/app_scope.dart';
import 'package:my_key_pocket/src/app/vault_controller.dart';
import 'package:my_key_pocket/src/domain/models/vault_item.dart';
import 'package:my_key_pocket/src/l10n/generated/app_localizations.dart';
import 'package:my_key_pocket/src/presentation/pages/change_password_page.dart';
import 'package:my_key_pocket/src/presentation/pages/create_vault_page.dart';
import 'package:my_key_pocket/src/presentation/pages/item_detail_page.dart';
import 'package:my_key_pocket/src/presentation/pages/item_form_page.dart';
import 'package:my_key_pocket/src/presentation/pages/onboarding_page.dart';
import 'package:my_key_pocket/src/presentation/pages/settings_page.dart';
import 'package:my_key_pocket/src/presentation/pages/unlock_page.dart';
import 'package:my_key_pocket/src/presentation/pages/vault_page.dart';
import 'package:my_key_pocket/src/presentation/widgets/privacy_shield.dart';

class MyKeyPocketApp extends StatefulWidget {
  const MyKeyPocketApp({this.controller, super.key});
  final VaultController? controller;
  @override
  State<MyKeyPocketApp> createState() => _MyKeyPocketAppState();
}

class _MyKeyPocketAppState extends State<MyKeyPocketApp>
    with WidgetsBindingObserver {
  final _navigator = GlobalKey<NavigatorState>();
  late Future<VaultController> _loading;
  VaultController? _controller;
  bool _wasUnlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loading = _load();
  }

  Future<VaultController> _load() async {
    final controller =
        widget.controller ?? VaultController(await AppDependencies.local());
    try {
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        throw StateError('App closed.');
      }
      _controller = controller;
      _wasUnlocked = controller.isUnlocked;
      controller.addListener(_changed);
      return controller;
    } on Object {
      if (_controller != controller) controller.dispose();
      rethrow;
    }
  }

  void _changed() {
    final unlocked = _controller!.isUnlocked;
    if (_wasUnlocked && !unlocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted)
          _navigator.currentState?.popUntil((route) => route.isFirst);
      });
    }
    _wasUnlocked = unlocked;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller?.foreground();
    } else {
      _controller?.background();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.removeListener(_changed);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<VaultController>(
        future: _loading,
        builder: (context, snapshot) {
          final controller = snapshot.data;
          return MaterialApp(
            navigatorKey: _navigator,
            title: 'MyKeyPocket',
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            // Chinese messages share a zh base; select Hant for native controls.
            supportedLocales: const [
              Locale('en'),
              Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
            ],
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
                useMaterial3: true,
                colorScheme:
                    ColorScheme.fromSeed(seedColor: const Color(0xFF315C4C)),
                inputDecorationTheme:
                    const InputDecorationTheme(border: OutlineInputBorder())),
            builder: (context, child) {
              final view =
                  PrivacyShield(child: child ?? const SizedBox.shrink());
              return controller == null
                  ? view
                  : AppScope(
                      controller: controller,
                      child: Listener(
                          onPointerDown: (_) => controller.markInteraction(),
                          child: view));
            },
            home: controller == null
                ? Builder(
                    builder: (context) => Scaffold(
                        body: Center(
                            child: snapshot.hasError
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                        Text(AppLocalizations.of(context)
                                            .storageOpenError),
                                        TextButton(
                                            onPressed: () {
                                              final loading = _load();
                                              // A fast failure can arrive before
                                              // FutureBuilder subscribes on the
                                              // next frame. It still displays
                                              // the error from this future.
                                              loading.ignore();
                                              setState(() {
                                                _loading = loading;
                                              });
                                            },
                                            child: Text(
                                                AppLocalizations.of(context)
                                                    .retry)),
                                      ])
                                : const CircularProgressIndicator())))
                : _VaultGate(controller: controller),
            onGenerateRoute: (settings) {
              final Widget page = switch (settings.name) {
                AppRoutes.createVault => const CreateVaultPage(),
                AppRoutes.settings => const _Unlocked(child: SettingsPage()),
                AppRoutes.changePassword =>
                  const _Unlocked(child: ChangePasswordPage()),
                AppRoutes.editItem => _Unlocked(
                    child:
                        ItemFormPage(item: settings.arguments as VaultItem?)),
                AppRoutes.item => _Unlocked(
                    child:
                        ItemDetailPage(itemId: settings.arguments! as String)),
                _ => const SizedBox.shrink(),
              };
              return MaterialPageRoute<void>(
                  settings: settings, builder: (_) => page);
            },
          );
        },
      );
}

class _VaultGate extends StatelessWidget {
  const _VaultGate({required this.controller});
  final VaultController controller;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (_, __) => controller.isUnlocked
            ? const VaultPage()
            : controller.hasVault
                ? const UnlockPage()
                : const OnboardingPage(),
      );
}

class _Unlocked extends StatelessWidget {
  const _Unlocked({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      AppScope.of(context).isUnlocked ? child : const SizedBox.shrink();
}
