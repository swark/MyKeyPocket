import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private(set) var vaultFiles: VaultFilesBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MyKeyPocketVaultFiles") {
      vaultFiles = VaultFilesBridge(messenger: registrar.messenger(), presenter: {
        var controller = registrar.viewController
        while let presented = controller?.presentedViewController { controller = presented }
        return controller
      })
      let clipboard = FlutterMethodChannel(name: "dev.mykeypocket/sensitive_clipboard",
                                           binaryMessenger: registrar.messenger())
      clipboard.setMethodCallHandler { call, result in
        guard call.method == "copy" else { result(FlutterMethodNotImplemented); return }
        guard let args = call.arguments as? [String: Any],
              let text = args["text"] as? String,
              let milliseconds = args["expiryMilliseconds"] as? Int,
              milliseconds > 0 else {
          result(FlutterError(code: "clipboard_unavailable", message: nil, details: nil))
          return
        }
        UIPasteboard.general.setItems(
          [[UTType.utf8PlainText.identifier: text]],
          options: [.localOnly: true,
                    .expirationDate: Date().addingTimeInterval(Double(milliseconds) / 1000)]
        )
        result(nil)
      }
    }
  }
}

/// Uses the system Files UI. Cloud authentication stays with the file provider.
final class VaultFilesBridge: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
  static let maxBytes = 16 * 1024 * 1024
  private let channel: FlutterMethodChannel
  private var pending: FlutterResult?
  private var exporting = false
  private var temporaryDirectory: URL?
  private(set) var activePicker: UIDocumentPickerViewController?
  private let presenter: () -> UIViewController?

  init(messenger: FlutterBinaryMessenger, channelName: String = "dev.mykeypocket/vault_files",
       presenter: (() -> UIViewController?)? = nil) {
    self.presenter = presenter ?? Self.presenter
    channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    super.init()
    // Staging folders contain only ciphertext, but should not become history
    // if the app was terminated while the system picker was open.
    let root = FileManager.default.temporaryDirectory
    for folder in (try? FileManager.default.contentsOfDirectory(at: root,
        includingPropertiesForKeys: nil)) ?? [] {
      let name = folder.lastPathComponent
      if name.hasPrefix("mkp-export-"),
         UUID(uuidString: String(name.dropFirst("mkp-export-".count))) != nil {
        try? FileManager.default.removeItem(at: folder)
      }
    }
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    do {
      if call.method == "getVaultDirectory" {
        var directory = try FileManager.default.url(
          for: .applicationSupportDirectory, in: .userDomainMask,
          appropriateFor: nil, create: true
        ).appendingPathComponent("MyKeyPocket", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
          attributes: [.protectionKey: FileProtectionType.complete])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        result(directory.path)
        return
      }
      guard call.method == "exportVault" || call.method == "importVault" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard pending == nil else {
        result(FlutterError(code: "busy", message: "A file operation is already open.", details: nil))
        return
      }
      guard let presenter = presenter(), presenter.viewIfLoaded?.window != nil,
            !presenter.isBeingDismissed else {
        result(FlutterError(code: "unavailable", message: "Unable to open Files.", details: nil))
        return
      }
      let picker: UIDocumentPickerViewController
      exporting = call.method == "exportVault"
      if exporting {
        guard let args = call.arguments as? [String: Any],
              let bytes = args["bytes"] as? FlutterStandardTypedData,
              bytes.data.count <= Self.maxBytes,
              let name = args["fileName"] as? String,
              name.range(of: #"^mykeypocket-[0-9]{8}\.mkpvault$"#,
                         options: .regularExpression) != nil else {
          throw CocoaError(.fileWriteInvalidFileName)
        }
        let directory = FileManager.default.temporaryDirectory
          .appendingPathComponent("mkp-export-" + UUID().uuidString, isDirectory: true)
        temporaryDirectory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent(name)
        try bytes.data.write(to: file, options: [.atomic, .completeFileProtection])
        picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
      } else {
        picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: false)
      }
      picker.delegate = self
      picker.allowsMultipleSelection = false
      picker.shouldShowFileExtensions = true
      pending = result
      activePicker = picker
      presenter.present(picker, animated: true)
      picker.presentationController?.delegate = self
    } catch {
      cleanup()
      let failure = error as NSError
      result(FlutterError(code: "file_error", message: "Unable to prepare the encrypted file.",
          details: ["domain": failure.domain, "code": failure.code]))
    }
  }

  private static func presenter() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow }
    var controller = window?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }

  static func readDocument(_ url: URL) throws -> Data {
    guard url.pathExtension.lowercased() == "mkpvault" else {
      throw CocoaError(.fileReadCorruptFile)
    }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    var coordinationError: NSError?
    var outcome: Result<Data, Error>?
    NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges,
                                  error: &coordinationError) { readable in
      outcome = Result {
        let values = try readable.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let size = values.fileSize,
              size <= maxBytes else { throw CocoaError(.fileReadTooLarge) }
        let file = try FileHandle(forReadingFrom: readable)
        defer { try? file.close() }
        var data = Data()
        while let chunk = try file.read(upToCount: min(64 * 1024, maxBytes + 1 - data.count)),
              !chunk.isEmpty {
          guard chunk.count <= maxBytes - data.count else { throw CocoaError(.fileReadTooLarge) }
          data.append(chunk)
        }
        return data
      }
    }
    if let error = coordinationError { throw error }
    guard let outcome = outcome else { throw CocoaError(.fileReadUnknown) }
    return try outcome.get()
  }

  func documentPicker(_ controller: UIDocumentPickerViewController,
                      didPickDocumentsAt urls: [URL]) {
    if exporting {
      finish(!urls.isEmpty)
      return
    }
    guard let url = urls.first else { finish(nil); return }
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let outcome = Result { try Self.readDocument(url) }
      DispatchQueue.main.async {
        switch outcome {
        case .success(let bytes): self?.finish(FlutterStandardTypedData(bytes: bytes))
        case .failure: self?.finish(FlutterError(
          code: "file_error", message: "Unable to read this encrypted vault file.", details: nil))
        }
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(exporting ? false : nil)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    if let picker = activePicker, picker.presentationController === presentationController {
      finish(exporting ? false : nil)
    }
  }

  private func finish(_ value: Any?) {
    let callback = pending
    pending = nil
    activePicker = nil
    cleanup()
    callback?(value)
  }

  private func cleanup() {
    if let directory = temporaryDirectory {
      try? FileManager.default.removeItem(at: directory)
    }
    temporaryDirectory = nil
  }
}
