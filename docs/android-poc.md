# Android POC

The Android APK supports the same encrypted vault format as the iOS POC. Use it
to test vault creation, login items, lock and unlock, changing the master
password, and manual export and restore of `.mkpvault` files.

## Install on a phone

Transfer the APK to the phone, open it in the file manager, and follow the
installation prompt. If prompted, allow that file manager to install the APK.
See [Android's installation instructions](https://support.google.com/pixelphone/answer/7391672).

To build locally from the project root:

```sh
flutter pub get
flutter build apk --release
```

The installable APK is `build/app/outputs/flutter-apk/app-release.apk`. The POC
uses application ID `dev.swarkkeypocket` and the local debug signing key.
It runs on Android 7.0 and newer and includes ARM64, ARMv7, and x86-64. Android
requires the same signing key for an in-place update. Export a backup before
uninstalling an app with an existing vault.

Android installs this package alongside the earlier `dev.mykeypocket.poc`.
To move an existing vault, export a `.mkpvault` backup in that app and restore it
in the new app before removing the old installation.

For emulator or USB debugging, use `flutter run -d DEVICE_ID` or
`adb install -r build/app/outputs/flutter-apk/app-release.apk`.

## Try the backup flow

1. Open MyKeyPocket, create a vault, and save a test login.
2. Open Settings → Export encrypted backup. Enter the master password and save
   the file to Downloads.
3. Delete the test item, then choose Restore encrypted backup. Select the saved
   file and enter its master password. Confirm that the test item returns.
4. Restart the app and unlock to verify the vault persisted.

The Android system picker also lists installed document providers. A signed-in
Google Drive provider can be used when it appears. Check the provider for upload
completion. The local workflow needs only Downloads.

## Native storage and file access

The active vault and its encrypted rollback journal are stored in Android's
private `noBackupFilesDir`. The manifest sets `allowBackup=false` and the app
window uses `FLAG_SECURE`. The
[Storage Access Framework](https://developer.android.com/training/data-storage/shared/documents-files)
opens and creates documents with scoped access to the chosen file. Import
reads at most 16 MiB of encrypted data, with a one-byte check for oversize
files. The shared Dart codec validates and authenticates the file before it
can replace the active vault.

## Development setup

On this Mac, Flutter is in `/opt/homebrew/share/flutter`, the Android SDK is
in `/opt/homebrew/share/android-commandlinetools`, and Java 17 is in
`.tooling/jdk-17.0.21+9/Contents/Home`. The existing Android 16 ARM64 emulator
is `MyKeyPocket_POC_API36`. Use `flutter doctor -v` to verify local tooling.

## Verification

On the Android 16 ARM64 emulator, the release-mode test APK created a vault,
saved a test login, exported it to Downloads through the native picker, restored
the deleted test login from that file, and unlocked it after an app restart. The
export also decrypted with the independent Python implementation. Physical
devices and signed-in cloud providers still need verification.
