import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// "teamn/secure": the artists' portfolio videos (lib/core/security/secure_screen.dart). iOS cannot block a recording, so the app is
  /// told when the screen is being recorded (or mirrored) and covers a protected video meanwhile.
  private var secureChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "teamn/secure", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "isCaptured":
        result(UIScreen.main.isCaptured)
      case "setSecure":
        result(nil) // Android's switch; nothing to do here
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    secureChannel = channel
    NotificationCenter.default.addObserver(forName: UIScreen.capturedDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
      self?.secureChannel?.invokeMethod("captureChanged", arguments: UIScreen.main.isCaptured)
    }
  }
}
