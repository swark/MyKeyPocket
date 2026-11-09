# Android architecture POC

Historical note: this page describes the earlier Android APK. The active source
now targets the iOS encryption/backup POC. Its new native file/storage bridge is
not yet implemented on Android; see [the current scope](crypto-backup-poc.md).

The Android POC packages the existing Flutter architecture into an installable
debug APK. It provides onboarding, create-vault, unlock, empty-vault, item-form,
and settings screens. The onboarding screen's **Explore app preview** button
opens the vault shell directly, without requiring credentials.

This preview does not encrypt, persist, import, or export credentials. Biometric
unlock is not connected. Creation and save controls remain disabled. Use it to
review navigation, screen layout, and the Android build setup.

## Android configuration

- Display name: `MyKeyPocket POC`
- Application ID and namespace: `dev.mykeypocket.poc` (temporary)
- Minimum Android API: 24 (Android 7.0), from the Flutter SDK
- Compile and target API: 36, from the Flutter SDK
- JVM target: 17
- Gradle and Android Gradle Plugin: pinned by the generated wrapper/settings
- APK signing: local debug key; no production signing configured
- Android system backup disabled with `android:allowBackup="false"`
- `FLAG_SECURE` is set by `MainActivity` to protect screenshots and system
  previews. The Flutter privacy overlay is retained as a second layer.

Debug/profile manifests include the Flutter development network permission.
The main manifest does not request network access or storage permissions.

## Toolchain on this Mac

- Flutter: `/opt/homebrew/share/flutter`
- Android SDK: `/opt/homebrew/share/android-commandlinetools`
- JDK: `.tooling/jdk-17.0.21+9/Contents/Home` inside the project (not tracked)
- Installed SDK packages: platform-tools, Android API 36, build-tools 36.0.0
- Emulator: `MyKeyPocket_POC_API36`, Android 16 ARM64 default system image

Flutter is configured with the SDK and JDK paths. JDK 17 was downloaded from
Eclipse Adoptium; Android command-line tools were installed through Homebrew.
Build tooling can additionally download its pinned NDK and Gradle dependencies.

On another machine, install a JDK and Android SDK, then point Flutter at the
machine-specific paths:

```sh
flutter config --android-sdk /path/to/android-sdk --jdk-dir /path/to/jdk
flutter doctor -v
```

Gradle file-system watching is disabled in `android/gradle.properties` after
observing a stall inside `NativeFileWatcher.startWatching0` on macOS 26. The
build completed after restarting Gradle with `org.gradle.vfs.watch=false`.

## Build and install

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --target-platform android-arm64
```

APK output: `build/app/outputs/flutter-apk/app-debug.apk`.

Connect an Android 7.0+ ARM64 phone with USB debugging enabled, authorize this
computer on the phone, and run:

```sh
/opt/homebrew/share/android-commandlinetools/platform-tools/adb devices
/opt/homebrew/share/android-commandlinetools/platform-tools/adb install -r \
  build/app/outputs/flutter-apk/app-debug.apk
/opt/homebrew/share/android-commandlinetools/platform-tools/adb shell am start \
  -n dev.mykeypocket.poc/.MainActivity
```

For hot reload, use `flutter run -d DEVICE_ID`. Build a different ABI explicitly
if the test device is not ARM64.

## Device checks

After installation, verify onboarding → app preview → settings, add-item form,
back navigation, and manual lock returning to the unlock screen. Check keyboard
resizing on the forms and background/foreground behavior. Screenshots and recent
app thumbnails must not reveal the app contents. These native behaviors require
device verification in addition to the Flutter widget tests.

## Initial verification — 2026-10-30

- `flutter analyze`: no issues.
- `flutter test`: 8 tests passed.
- ARM64 debug APK built successfully and APK Signature Scheme v2 verified.
- APK installed successfully on the Android 16 ARM64 emulator.
- Cold launch reported `Status: ok`; the activity was resumed and its window
  reached `HAS_DRAWN`.
- `dumpsys window` confirmed `SECURE` on the activity's window.
- Native UI smoke checks reached the vault preview, settings, and item form;
  manual lock returned to the unlock screen.
- Runtime error logs contained no `AndroidRuntime` or Flutter errors during
  the smoke check.

`flutter doctor` still reports some Android SDK licenses as unaccepted and the
uninstalled iOS toolchain. Neither prevented the Android POC build or emulator
run; licenses for the installed build dependencies were accepted during setup.
