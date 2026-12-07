import Flutter
import UIKit
import UserNotifications
import Security
import AppTrackingTransparency

private final class DemoNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
  func userNotificationCenter(_ center: UNUserNotificationCenter,
                              willPresent notification: UNNotification,
                              withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    completionHandler([.alert, .sound, .badge])
  }
  func userNotificationCenter(_ center: UNUserNotificationCenter,
                              didReceive response: UNNotificationResponse,
                              withCompletionHandler completionHandler: @escaping () -> Void) {
    if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
       response.notification.request.trigger is UNPushNotificationTrigger {
      let report = {
        TGDemoReportPushOpen()
        completionHandler()
      }
      if Thread.isMainThread { report() } else { DispatchQueue.main.async(execute: report) }
    } else {
      completionHandler()
    }
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let notificationDelegate = DemoNotificationDelegate()
  private var pushChannel: FlutterMethodChannel?
  private var apnsId: String?

  override func application(_ application: UIApplication,
                            didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
    let id = deviceToken.map { String(format: "%02x", $0) }.joined()
    if id != apnsId {
      apnsId = id
      pushChannel?.invokeMethod("registrationChanged", arguments: nil)
    }
  }

  private func registerPush(_ result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
      DispatchQueue.main.async {
        guard granted else { result(nil); return }
        if let id = self.apnsId {
          let environment = Bundle.main.object(forInfoDictionaryKey: "DemoAPNsEnvironment") as? String
          result(["channel": "apple", "id": id, "isTest": environment == "development"])
        } else {
          UIApplication.shared.registerForRemoteNotifications()
          result(nil)
        }
      }
    }
  }

  // Optional TGDiagnostics host hook. The standalone Demo also builds with older SDK releases.
  @objc(tangeDiagnosticsRequestTrackingAuthorization:)
  func requestDiagnosticTrackingAuthorization(_ completion: @escaping () -> Void) {
    guard #available(iOS 14, *), UIApplication.shared.applicationState == .active,
          ATTrackingManager.trackingAuthorizationStatus == .notDetermined else {
      completion()
      return
    }
    ATTrackingManager.requestTrackingAuthorization { _ in
      DispatchQueue.main.async { completion() }
    }
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if UNUserNotificationCenter.current().delegate == nil {
      UNUserNotificationCenter.current().delegate = notificationDelegate
    }
    if let controller = window?.rootViewController as? FlutterViewController {
      let push = FlutterMethodChannel(name: "com.tange365.icam365/demo_push", binaryMessenger: controller.binaryMessenger)
      push.setMethodCallHandler { [weak self] call, result in
        guard call.method == "register", let host = self else { result(FlutterMethodNotImplemented); return }
        host.registerPush(result)
      }
      pushChannel = push
      // Read-only Demo gate using the SDK diagnostic store's persisted flag.
      let localAds = FlutterMethodChannel(
        name: "com.tange365.icam365/demo_local_ads", binaryMessenger: controller.binaryMessenger)
      localAds.setMethodCallHandler { call, result in
        switch call.method {
        case "isEnabled":
          result(UserDefaults.standard.bool(forKey: "useLocalAdConfig"))
        case "mixedSplashPlacementId":
          result(Self.localMixedSplashPlacementId())
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      let appInfo = FlutterMethodChannel(
        name: "com.tange365.icam365/demo_app_info", binaryMessenger: controller.binaryMessenger)
      appInfo.setMethodCallHandler { call, result in
        guard call.method == "getAppInfo" else { result(FlutterMethodNotImplemented); return }
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String else {
          result(FlutterError(code: "app_info", message: "Unable to read installed app version", details: nil)); return
        }
        result(["version": version, "buildNumber": build])
      }
      let channel = FlutterMethodChannel(
        name: "com.tange365.icam365/demo_session", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { call, result in
        var query: [String: Any] = [
          kSecClass as String: kSecClassGenericPassword,
          kSecAttrService as String: "com.tange365.icam365.demo.session.v1",
          kSecAttrAccount as String: "session"
        ]
        func failure() {
          result(FlutterError(code: "session_storage", message: "无法访问安全登录状态，请重试", details: nil))
        }
        switch call.method {
        case "read":
          query[kSecReturnData as String] = true
          query[kSecMatchLimit as String] = kSecMatchLimitOne
          var item: CFTypeRef?
          let status = SecItemCopyMatching(query as CFDictionary, &item)
          if status == errSecItemNotFound { result(nil) }
          else if status == errSecSuccess, let data = item as? Data,
                  let value = String(data: data, encoding: .utf8) { result(value) }
          else { failure() }
        case "write":
          guard let value = call.arguments as? String, let data = value.data(using: .utf8) else {
            failure(); return
          }
          let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
          ]
          var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
          if status == errSecItemNotFound {
            query.merge(attributes) { _, new in new }
            status = SecItemAdd(query as CFDictionary, nil)
          }
          if status == errSecSuccess { result(nil) } else { failure() }
        case "delete":
          let status = SecItemDelete(query as CFDictionary)
          if status == errSecSuccess || status == errSecItemNotFound { result(nil) }
          else { failure() }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Demo-only lookup. Flutter receives one business placement ID, never the
  /// private local configuration or network credentials stored beside it.
  private static func localMixedSplashPlacementId() -> String? {
    let defaults = UserDefaults.standard
    guard defaults.bool(forKey: "useLocalAdConfig") else { return nil }
    let channel = defaults.string(forKey: "tangeLocalAdConfigChannel") == "overseas"
      ? "overseas" : "domestic"
    guard let support = FileManager.default.urls(
      for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
    let file = support.appendingPathComponent("TangeLocalAdConfig/local-ad-\(channel).json")
    guard let data = try? Data(contentsOf: file),
          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return nil
    }
    if let explicit = root["demoMixedSplashPlacementId"] as? String,
       !explicit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return explicit.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    guard let platforms = root["platforms"] as? [[String: Any]],
          let topOn = platforms.first(where: {
            ($0["name"] as? String)?.lowercased() == "topon"
          }),
          let placements = topOn["placements"] as? [[String: Any]] else { return nil }
    let splash = placements.compactMap { placement -> String? in
      guard (placement["adType"] as? String)?.lowercased() == "splash",
            (placement["switch"] as? NSNumber)?.boolValue != false,
            let id = placement["adId"] as? String else { return nil }
      let value = id.trimmingCharacters(in: .whitespacesAndNewlines)
      return value.isEmpty ? nil : value
    }
    // Demo seed order is cold start, mixed splash, then other splash scenarios.
    return splash.count > 1 ? splash[1] : nil
  }
}
