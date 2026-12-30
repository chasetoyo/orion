import Flutter
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    deleteBiometricSignIn()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Earlier builds could save the account's password behind Face ID. The
  /// feature is gone, and the Keychain outlives both updates and uninstalls.
  /// Deleting needs no scan, and finding nothing is the normal case.
  private func deleteBiometricSignIn() {
    let query: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: "orion_biometric_sign_in",
    ]
    SecItemDelete(query as CFDictionary)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SharedDocumentsPlugin") {
      SharedDocumentsPlugin.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PictureSharePlugin") {
      PictureSharePlugin.register(with: registrar)
    }
  }
}
