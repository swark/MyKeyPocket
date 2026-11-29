# iOS architecture POC

The current development target is the iPhone Simulator. It can run the POC
without a physical device or a provisioning profile. The existing Android
runner is retained for future development.

## Configuration

- Display name: `MyKeyPocket POC`
- Bundle identifier: `dev.mykeypocket`
- Minimum deployment target: iOS 15.0
- Runner language: Swift
- Dependencies: Swift Package Manager through Flutter's generated package
- The local development team selection is retained; no signing certificates or provisioning profiles are committed.

The runner uses Flutter's scene lifecycle. `SceneDelegate` places an opaque
native cover over the window when the scene resigns active or enters the
background, then removes it when the scene becomes active. The Flutter privacy
overlay remains in place too. This covers app-switcher previews; it does not
prevent screenshots taken by a user while the app is active.

Encryption, persistent vault storage, login-item editing, and encrypted file
import/export are now connected. See the
[encryption and cloud-backup walkthrough](crypto-backup-poc.md). Biometric unlock
and AutoFill remain outside the POC. A vault can only be opened after successful
creation, unlock, or authenticated import; there is no preview bypass.

## Existing toolchain on this Mac

Xcode 27.0 is installed at `/Applications/Xcode.app`. The system's default
developer directory points to Command Line Tools, so commands for this project
explicitly set:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

This avoids changing the system-wide `xcode-select` setting. Xcode's iOS runtimes
were already installed; no additional runtime download was needed. This POC
uses a dedicated iPhone 17 simulator named `MyKeyPocket_POC_iPhone` on iOS 27.0
(UDID `745A4E8F-B1DD-4B13-8C8C-C693A1A7F672`).

## Build and run

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
flutter pub get
flutter build ios --simulator --debug --no-codesign
xcrun simctl boot MyKeyPocket_POC_iPhone
open -a /Applications/Xcode.app/Contents/Applications/DeviceHub.app
flutter run -d MyKeyPocket_POC_iPhone
```

If the simulator is already booted, skip the `simctl boot` step. The build
output is `build/ios/iphonesimulator/Runner.app`. This is a simulator app, not a
signed `.ipa` for distribution or installation on a physical iPhone.

Xcode 27 displays simulators in Device Hub. Xcode 26 or earlier uses
`open -a Simulator` instead.

To install and launch the already-built simulator app:

```sh
xcrun simctl install MyKeyPocket_POC_iPhone \
  build/ios/iphonesimulator/Runner.app
xcrun simctl launch MyKeyPocket_POC_iPhone dev.mykeypocket
```

## Verification commands

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
flutter analyze
flutter test
flutter test integration_test/poc_smoke_test.dart -d MyKeyPocket_POC_iPhone
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,name=MyKeyPocket_POC_iPhone' \
  -only-testing:RunnerTests -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO
```

The integration entry point exercises navigation, real cryptography, on-device
encrypted persistence, backup/restore, and restart using an isolated test
directory. Its deterministic backup workflow uses a memory file provider. Native
XCTest separately checks system export-picker presentation and cancellation,
coordinated document reads, size/extension limits, and the privacy cover.

Verified on 2026-10-30 with Xcode 27.0 and the iOS 27.0 iPhone 17 simulator:

- Simulator debug build succeeded with code signing disabled.
- Static analysis: no issues.
- Crypto/application/widget tests: 21 passed.
- On-simulator integration tests: 3 passed.
- Native Files/private-storage/privacy tests: 4 passed.
- Independent Python/Dart vault interoperability passed in both directions.

The original scaffold's native report is at `build/ios/poc-native-tests.xcresult`.
The final crypto/file-picker report is
`build/ios/poc-crypto-native-final.xcresult`.

## Interface languages

The app supports English and Traditional Chinese, following the device's
preferred supported language. On iOS, the app declares `en` and `zh-Hant`,
including native system UI. Unsupported languages fall back to English.
Changing the language translates the interface only; it does not rewrite vault
contents, master passwords, or authenticated file metadata.

The language-specific integration workflow creates a vault in Chinese, saves
mixed Chinese/English content, exports and restores an encrypted backup using
a memory file provider, then switches to English, restarts, and unlocks again:

```sh
flutter test integration_test/chinese_smoke_test.dart -d DEVICE_ID
```

Verified on 2026-11-29: static analysis clean; all 30 unit/application/widget
tests and all 4 iOS simulator integration tests passed. Language verification
used a fresh iPhone 18 Pro simulator named `MyKeyPocket_Chinese_Verification`
on iOS 27.0 after the older POC simulator stalled during startup. No existing
simulator data was erased. Remote cloud upload/download still requires separate
device/account verification.

## Physical iPhone

Open `ios/Runner.xcworkspace` in Xcode and select the desired development team
under Signing & Capabilities. A physical-device build requires the device to be
paired and signing to be configured. Neither is needed for this simulator POC.

The bundle identifier changed from `dev.mykeypocket.poc` to `dev.mykeypocket`.
iOS treats the new identifier as a separate app with a separate data container.
Before switching from an installed older POC, export its encrypted `.mkpvault`
backup, then restore that backup in the new app. Keep the older installation
until the restored vault has been verified. All Runner and RunnerTests build
configurations use the new identifier; Apple must still accept it for your
selected signing team.

Official setup reference: [Flutter iOS setup](https://docs.flutter.dev/platform-integration/ios/setup).
