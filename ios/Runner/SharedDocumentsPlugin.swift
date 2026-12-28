import Flutter
import UIKit

/// Receives files other apps share to Orion or open in it, and hands them to
/// `ChannelSharedDocuments` in Dart.
///
/// Returning true from the scene callbacks matters: Flutter would otherwise
/// treat the file's URL as a deep link and try to navigate to it.
final class SharedDocumentsPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private struct Waiting {
    let url: URL
    /// iOS copies a shared file into the app's own Inbox and never clears it.
    let isCopy: Bool

    func discard() {
      if isCopy { try? FileManager.default.removeItem(at: url) }
    }
  }

  private let channel: FlutterMethodChannel
  private var waiting: Waiting?

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "orion/shared_documents", binaryMessenger: registrar.messenger())
    let plugin = SharedDocumentsPlugin(channel: channel)
    registrar.addMethodCallDelegate(plugin, channel: channel)
    registrar.addSceneDelegate(plugin)
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    receive(connectionOptions?.urlContexts ?? [])
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    receive(URLContexts)
  }

  private func receive(_ contexts: Set<UIOpenURLContext>) -> Bool {
    guard let file = contexts.first(where: { $0.url.isFileURL }) else { return false }
    waiting?.discard()
    waiting = Waiting(url: file.url, isCopy: !file.options.openInPlace)
    channel.invokeMethod("arrived", arguments: nil)
    return true
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "take", let maxBytes = call.arguments as? Int else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let file = waiting else {
      result(nil)
      return
    }
    waiting = nil
    DispatchQueue.global(qos: .userInitiated).async {
      let answer = Self.read(file, maxBytes: maxBytes)
      DispatchQueue.main.async { result(answer) }
    }
  }

  private static func read(_ file: Waiting, maxBytes: Int) -> Any {
    let scoped = file.url.startAccessingSecurityScopedResource()
    defer {
      if scoped { file.url.stopAccessingSecurityScopedResource() }
      file.discard()
    }
    do {
      let size = try file.url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      if size > maxBytes {
        return FlutterError(code: "too_large", message: nil, details: nil)
      }
      let data = try Data(contentsOf: file.url)
      return [
        "name": file.url.lastPathComponent,
        "bytes": FlutterStandardTypedData(bytes: data),
      ] as [String: Any]
    } catch {
      return FlutterError(code: "unopenable", message: error.localizedDescription, details: nil)
    }
  }
}
