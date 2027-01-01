import AppTrackingTransparency
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShootingstarTracking")
    else { return }
    FlutterMethodChannel(name: "shootingstar/tracking", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        if call.method == "askTracking" {
          // 0: not determined (lib/services/tracking.dart asks again).
          ATTrackingManager.requestTrackingAuthorization { status in
            DispatchQueue.main.async { result(Int(status.rawValue)) }
          }
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
  }
}
