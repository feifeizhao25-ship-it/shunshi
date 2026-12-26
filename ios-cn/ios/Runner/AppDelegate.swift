import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let widgetChannelName = "com.shunshi.app/home_widget"
  private let appGroup = "group.com.shunshi.app"
  private let launchRouteKey = "launch_route"
  private var widgetChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let url = launchOptions?[.url] as? URL {
      rememberRoute(from: url)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: widgetChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    widgetChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "gone", message: "引擎已释放", details: nil))
        return
      }
      switch call.method {
      case "saveSnapshot":
        self.saveSnapshot(call.arguments as? [String: Any] ?? [:])
        result(true)
      case "reloadWidgets":
        if #available(iOS 14.0, *) {
          WidgetCenter.shared.reloadAllTimelines()
        }
        result(true)
      case "consumeLaunchRoute":
        result(self.consumeLaunchRoute())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    rememberRoute(from: url)
    return super.application(app, open: url, options: options)
  }

  private func saveSnapshot(_ data: [String: Any]) {
    guard let defaults = UserDefaults(suiteName: appGroup) else { return }
    defaults.set(data["solar_term"] as? String ?? "", forKey: "solar_term")
    defaults.set(data["today_one_thing"] as? String ?? "", forKey: "today_one_thing")
    defaults.set(data["streak_label"] as? String ?? "", forKey: "streak_label")
    defaults.set(data["empty_hint"] as? String ?? "", forKey: "empty_hint")
    defaults.set(data["deep_link"] as? String ?? "/solar", forKey: "deep_link")
    defaults.set((data["days_to_next"] as? NSNumber)?.intValue ?? 0, forKey: "days_to_next")
    defaults.synchronize()
  }

  private func rememberRoute(from url: URL) {
    guard url.scheme == "shunshi" else { return }
    let path = url.path.isEmpty ? "/solar" : url.path
    UserDefaults(suiteName: appGroup)?.set(path, forKey: launchRouteKey)
  }

  private func consumeLaunchRoute() -> String? {
    let defaults = UserDefaults(suiteName: appGroup)
    let route = defaults?.string(forKey: launchRouteKey)
    defaults?.removeObject(forKey: launchRouteKey)
    return route
  }
}
