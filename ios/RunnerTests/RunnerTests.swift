import Flutter
import UIKit
import XCTest

@testable import Runner

class RunnerTests: XCTestCase {

  @MainActor
  func testExportPresentsSystemPickerAndCancellationReturnsFalse() async throws {
    let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    let flutter = try XCTUnwrap(windows.compactMap {
      $0.rootViewController as? FlutterViewController
    }.first)
    let scene = try XCTUnwrap(windows.first?.windowScene)
    let presenter = flutter
    try await Task.sleep(nanoseconds: 300_000_000)
    let delegate = try XCTUnwrap(UIApplication.shared.delegate as? AppDelegate)
    let bridge = try XCTUnwrap(delegate.vaultFiles)
    var value: Any?
    bridge.handle(FlutterMethodCall(methodName: "exportVault", arguments: [
      "bytes": FlutterStandardTypedData(bytes: Data("public encrypted-file fixture".utf8)),
      "fileName": "mykeypocket-20261030.mkpvault"
    ]), result: { value = $0 })
    // The Files UI is an out-of-process service. UIKit defers presentation
    // until that service is ready, so wait for the real presentation.
    for _ in 0..<200 {
      if presenter.presentedViewController != nil { break }
      try await Task.sleep(nanoseconds: 100_000_000)
    }
    XCTAssertNil(value, "Unexpected bridge result: \(String(describing: value))")
    let picker = try XCTUnwrap(bridge.activePicker)
    XCTAssertNotNil(presenter.presentedViewController,
        "System picker did not present in active scene \(scene.activationState.rawValue).")
    bridge.documentPickerWasCancelled(picker)
    XCTAssertEqual(value as? Bool, false)
    picker.dismiss(animated: false)
  }

  @MainActor
  func testPrivateStorageDirectoryIsUsableAndExcludedFromAutomaticBackup() throws {
    let delegate = try XCTUnwrap(UIApplication.shared.delegate as? AppDelegate)
    let bridge = try XCTUnwrap(delegate.vaultFiles)
    var response: Any?
    bridge.handle(FlutterMethodCall(methodName: "getVaultDirectory", arguments: nil),
                  result: { response = $0 })
    let path = try XCTUnwrap(response as? String)
    let directory = URL(fileURLWithPath: path)
    let values = try directory.resourceValues(forKeys: [.isDirectoryKey, .isExcludedFromBackupKey])
    XCTAssertEqual(values.isDirectory, true)
    XCTAssertEqual(values.isExcludedFromBackup, true)
  }

  func testCoordinatedReadAcceptsOnlyBoundedVaultFiles() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let bytes = Data("encrypted-fixture-bytes".utf8)
    let valid = directory.appendingPathComponent("backup.mkpvault")
    try bytes.write(to: valid)
    XCTAssertEqual(try VaultFilesBridge.readDocument(valid), bytes)
    let other = directory.appendingPathComponent("backup.txt")
    try bytes.write(to: other)
    XCTAssertThrowsError(try VaultFilesBridge.readDocument(other))
    let maximum = directory.appendingPathComponent("maximum.mkpvault")
    try Data(count: VaultFilesBridge.maxBytes).write(to: maximum)
    XCTAssertEqual(try VaultFilesBridge.readDocument(maximum).count, VaultFilesBridge.maxBytes)
    let oversized = directory.appendingPathComponent("large.mkpvault")
    try Data(count: VaultFilesBridge.maxBytes + 1).write(to: oversized)
    XCTAssertThrowsError(try VaultFilesBridge.readDocument(oversized))
  }

  @MainActor
  func testPrivacyCoverIsOpaqueIdempotentAndRemovedOnReturn() {
    let delegate = SceneDelegate()
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    delegate.window = window

    delegate.showPrivacyCover()
    delegate.showPrivacyCover()

    let covers = window.subviews.filter {
      $0.accessibilityIdentifier == "native-privacy-cover"
    }
    XCTAssertEqual(covers.count, 1)
    XCTAssertEqual(covers.first?.frame, window.bounds)
    XCTAssertEqual(covers.first?.isOpaque, true)
    XCTAssertEqual(covers.first?.backgroundColor?.cgColor.alpha, 1)

    delegate.hidePrivacyCover()
    XCTAssertFalse(window.subviews.contains {
      $0.accessibilityIdentifier == "native-privacy-cover"
    })

    delegate.showPrivacyCover()
    XCTAssertTrue(window.subviews.contains {
      $0.accessibilityIdentifier == "native-privacy-cover"
    })
  }

}
