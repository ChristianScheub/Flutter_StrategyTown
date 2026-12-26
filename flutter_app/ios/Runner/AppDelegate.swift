import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    // For the music (lib/services/music): beside no music of the player's own. The mute switch needs no asking.
    if let registrar = self.registrar(forPlugin: "RivalburgMusic") {
      FlutterMethodChannel(name: "rivalburg/music", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
        if call.method == "mustStaySilent" {
          result(AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
