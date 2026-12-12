import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override init() {
    super.init()
    passDemoTour() // before the Flutter engine starts and reads its preferences
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    excludeReadingsFromBackup()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Simulator builds only: hands the demo screenshot tour's recipe (launch argument `-loopholeTour <recipe>`) to
  /// the Dart side as a file in the app's caches folder (path_provider's temporary directory). See lib/demo_tour.dart.
  private func passDemoTour() {
    #if targetEnvironment(simulator)
    guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
    let file = caches.appendingPathComponent("loophole_tour.txt")
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "-loopholeTour"), i + 1 < args.count {
      try? args[i + 1].write(to: file, atomically: true, encoding: .utf8)
    } else {
      try? FileManager.default.removeItem(at: file)
    }
    #endif
  }

  /// Readings live in Application Support. Marking the folder keeps everything in it out of device and iCloud backups.
  private func excludeReadingsFromBackup() {
    do {
      var folder = try FileManager.default.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try folder.setResourceValues(values)
    } catch {
      NSLog("Loophole: could not exclude readings from backup: \(error.localizedDescription)")
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
