import AVFoundation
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
    // For the music (lib/services/music): beside no music of the player's own. The mute switch needs no asking.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RivalburgMusic") {
      FlutterMethodChannel(name: "rivalburg/music", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
        if call.method == "mustStaySilent" {
          result(AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    // The age group the law asks the app to ask for (lib/services/age_signal); nothing comes back.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RivalburgAge") {
      FlutterMethodChannel(name: "rivalburg/age", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
        if call.method == "ask" {
          AgeSignal.ask()
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}
