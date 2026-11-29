# MyKeyPocket

MyKeyPocket is an open-source, local-first password vault for iOS and Android.
It is designed to encrypt vault data on-device with a master password known only
to the user. There is no account system, backend, plaintext upload, password
recovery, or automatic cloud synchronization.

> **Current status:** working iOS encryption and manual-backup POC. Vault creation,
> encrypted persistence, login items, lock/unlock, password changes, and encrypted
> import/export are connected. Face ID and AutoFill are not yet enabled. This POC
> has not received an independent security review.

## Architecture

The code follows a ports-and-adapters boundary:

```text
presentation -> application -> domain <- infrastructure
```

- `domain` contains vault models and interfaces without UI dependencies.
- `application` coordinates use cases such as save, import, password change,
  locking, biometric enrollment, and clipboard clearing.
- `infrastructure` implements cryptography and platform I/O behind domain ports.
- `presentation` contains the Flutter application shell and pages.
- `app` is the composition root and routing layer.

See [docs/architecture.md](docs/architecture.md) and
[docs/vault-format-v1.md](docs/vault-format-v1.md).

For the current scope and backup walkthrough, see
[Encryption and cloud-backup POC](docs/crypto-backup-poc.md). Export to iCloud
Drive or an enabled Google Drive location through the iOS Files picker; cloud
upload completion is managed by the selected provider.

## Languages

The interface supports English and Traditional Chinese and follows the device's
preferred supported language. Other languages fall back to English. iOS also
declares `en` and `zh-Hant` so system file pickers can follow the app language.
Vault contents, passwords, filenames, and the encrypted file format are unchanged
when switching languages.

Translations live in `lib/src/l10n/app_en.arb` and `app_zh.arb` (Traditional
Chinese). The `app_zh_Hant.arb` locale inherits the Chinese messages. Run
`flutter pub get` or `flutter gen-l10n` to regenerate the ignored Dart files.
The implementation uses Flutter's [localization support](https://docs.flutter.dev/ui/internationalization).

## Local setup

The scaffold uses Flutter 3.47.8 and Dart 3.13.7. The iOS bundle identifier is
`dev.mykeypocket`; the earlier Android runner retains `dev.mykeypocket.poc`.
Changing the iOS identifier creates a separate app and data container. Export
an encrypted backup from an installed older POC before switching, then restore
it in the new app.

For the crypto, storage, application, and widget test suite:

```sh
flutter pub get
flutter analyze
flutter test
```

To build and run the iOS POC on this Mac:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
flutter build ios --simulator --debug --no-codesign
xcrun simctl boot MyKeyPocket_POC_iPhone
open -a /Applications/Xcode.app/Contents/Applications/DeviceHub.app
flutter run -d MyKeyPocket_POC_iPhone
```

Skip the `simctl boot` command if the simulator is already running. See
[iOS POC setup and verification](docs/ios-poc.md) for integration tests,
native privacy protection, and physical-device signing.

The previously built Android UI preview is retained. The new native Files and
private-storage bridge currently targets iOS; Android integration is not yet
connected. To build the Android runner:

```sh
flutter build apk --debug --target-platform android-arm64
```

The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`. See
[Android POC setup and installation](docs/android-poc.md) for toolchain paths,
installation commands, and the preview's current boundaries.

## Security development rule

Never replace a missing security adapter with toy or home-grown encryption. The
crypto adapter must be implemented only together with documented parameters,
known-answer test vectors, tamper tests, wrong-password tests, and an independent
format implementation or compatibility fixture.

## License and brand

Source code is licensed under GNU GPL version 3 only (see [LICENSE](LICENSE)).
The MyKeyPocket name, logo, and brand assets are not licensed for unauthorized
redistribution or use in
unofficial builds.
