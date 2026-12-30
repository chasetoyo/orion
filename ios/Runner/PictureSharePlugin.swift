import Flutter
import MessageUI
import UIKit

/// Opens a new message with a picture attached, for `ChannelPictureSharer` in
/// Dart.
///
/// Messages is the only app iOS lets Orion hand a picture to by name.
/// Instagram, Facebook and Snapchat want an ID from their own developer
/// programmes, and WhatsApp and X take pictures through the share menu only.
final class PictureSharePlugin: NSObject, FlutterPlugin, MFMessageComposeViewControllerDelegate {
  /// The call waiting for the message to be sent or put away.
  private var pending: FlutterResult?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "orion/picture_share", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(PictureSharePlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "available":
      let apps: [String] = Self.canMessage ? ["messages"] : []
      result(apps)
    case "share":
      guard let arguments = call.arguments as? [String: String],
        arguments["app"] == "messages",
        let path = arguments["path"]
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      message(URL(fileURLWithPath: path), result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static var canMessage: Bool {
    MFMessageComposeViewController.canSendText()
      && MFMessageComposeViewController.canSendAttachments()
  }

  private func message(_ picture: URL, result: @escaping FlutterResult) {
    guard Self.canMessage, pending == nil, let presenter = Self.topViewController() else {
      result(FlutterError(code: "unavailable", message: nil, details: nil))
      return
    }
    let composer = MFMessageComposeViewController()
    composer.messageComposeDelegate = self
    guard composer.addAttachmentURL(picture, withAlternateFilename: nil) else {
      result(FlutterError(code: "unreadable", message: nil, details: nil))
      return
    }
    pending = result
    presenter.present(composer, animated: true)
  }

  func messageComposeViewController(
    _ controller: MFMessageComposeViewController,
    didFinishWith outcome: MessageComposeResult
  ) {
    controller.dismiss(animated: true)
    // Cancelling is the driver changing their mind, not a failure.
    pending?(
      outcome == .failed ? FlutterError(code: "not_sent", message: nil, details: nil) : nil)
    pending = nil
  }

  private static func topViewController() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    var top = windows.first(where: { $0.isKeyWindow })?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }
}
