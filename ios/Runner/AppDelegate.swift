import Flutter
import UIKit
import WidgetKit
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var deepLinkChannel: FlutterMethodChannel?
  private var widgetChannel: FlutterMethodChannel?
  // 꺼진 상태에서 링크로 열리면 Dart 가 아직 없어 push 가 버려진다. Dart 가 가져갈 때까지 둔다.
  var pendingDeepLink: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // DTA-4-5: 백그라운드 아이솔레이트는 새 FlutterEngine에서 뜨므로 플러그인이
    // 하나도 등록돼 있지 않다. workmanager_apple의 BackgroundWorker가 엔진 기동 직후
    // flutterPluginRegistrantCallback을 부르는데, 그 값은 이 호출로만 채워지고
    // 기본값은 nil이다. 빠뜨리면 백그라운드에서 첫 플러그인 호출(geolocator,
    // drift/sqlite3, supabase, flutter_local_notifications)이 MissingPluginException으로
    // 터지고 디스패처의 최상위 catch가 삼켜 조용히 실패한다.
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }

    // DTA-4-5: BGTaskScheduler는 앱이 실행을 마치기 **전에** 식별자를 등록해야 한다.
    // 이 호출이 없으면 Dart의 registerPeriodicTask()가 제출하는 시점에
    // BGTaskScheduler.submit이 BGTaskSchedulerErrorCodeNotPermitted로 throw하고,
    // 플러그인이 'Could not schedule BGAppRefreshTask ...' 로만 로그한다.
    // 식별자는 Info.plist의 BGTaskSchedulerPermittedIdentifiers 및
    // GeofenceWorkManagerService._geofenceTaskId와 정확히 일치해야 한다.
    //
    // 주의: iOS는 Dart가 넘긴 frequency와 inputData를 **무시한다**. 재스케줄 주기는
    // 아래 하드코딩 값 하나뿐이므로, BatteryOptimizationService의 배터리 적응형
    // 간격(15/30/60분)은 Android에서만 실제로 반영된다.
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: "geofence_check_unique_id",
      frequency: NSNumber(value: 15 * 60)  // = GeofenceWorkManagerService.startMonitoring 기본 intervalMinutes
    )

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // UIScene 에서는 didFinishLaunching 시점에 window 가 없다. 플러그인 등록과 채널 생성은 여기서 한다.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()

    // Setup deep link channel for OAuth callbacks
    deepLinkChannel = FlutterMethodChannel(
      name: "kr.bluesky.dodo/deeplink",
      binaryMessenger: messenger
    )

    deepLinkChannel?.setMethodCallHandler { [weak self] (call, result) in
      guard call.method == "getInitialLink" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.pendingDeepLink)
      self?.pendingDeepLink = nil
    }

    // Setup widget channel for WidgetKit refresh
    widgetChannel = FlutterMethodChannel(
      name: "kr.bluesky.dodo/widget",
      binaryMessenger: messenger
    )
    widgetChannel?.setMethodCallHandler { [weak self] (call, result) in
      self?.handleWidgetMethodCall(call, result: result)
    }
  }

  // Handle widget-related method calls from Flutter
  private func handleWidgetMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "forceUpdateWidgets":
      if #available(iOS 14.0, *) {
        // Force UserDefaults synchronization before reload
        if let defaults = UserDefaults(suiteName: "group.kr.bluesky.dodo") {
          defaults.synchronize()
        }
        WidgetCenter.shared.reloadAllTimelines()
        result(true)
      } else {
        result(false)
      }

    case "reloadWidget":
      if #available(iOS 14.0, *) {
        if let kind = call.arguments as? String {
          WidgetCenter.shared.reloadTimelines(ofKind: kind)
          result(true)
        } else {
          result(FlutterError(code: "INVALID_ARGUMENT", message: "Widget kind required", details: nil))
        }
      } else {
        result(false)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // URL Scheme deep links (OAuth callback). SceneDelegate 가 부른다.
  func forwardDeepLink(_ url: URL) {
    // Flutter 딥링크 채널로는 **앱 자신의 스킴만** 넘긴다.
    // Google 콜백(com.googleusercontent.apps.*)도 code 를 달고 와서, 거르지 않으면
    // DeepLinkService 가 Supabase 세션 교환에 써 버린다. 그쪽은 google_sign_in 이 처리한다.
    if url.scheme == "kr.bluesky.dodo" {
      deepLinkChannel?.invokeMethod("onDeepLink", arguments: url.absoluteString)
    }
  }

  // Universal Links
  func forwardUniversalLink(_ userActivity: NSUserActivity) {
    if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
       let url = userActivity.webpageURL {
      deepLinkChannel?.invokeMethod("onDeepLink", arguments: url.absoluteString)
    }
  }
}

// super 호출이 플러그인들에게 이벤트를 넘긴다. 빼면 google_sign_in(캘린더) 콜백이 끊긴다.
class SceneDelegate: FlutterSceneDelegate {
  private var appDelegate: AppDelegate? { UIApplication.shared.delegate as? AppDelegate }

  // 앱이 꺼진 상태에서 링크로 열리면 openURLContexts 가 아니라 여기로 온다.
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let url = connectionOptions.urlContexts.first(where: { $0.url.scheme == "kr.bluesky.dodo" })?.url {
      appDelegate?.pendingDeepLink = url.absoluteString
    } else if let url = connectionOptions.userActivities.first(where: {
      $0.activityType == NSUserActivityTypeBrowsingWeb
    })?.webpageURL {
      appDelegate?.pendingDeepLink = url.absoluteString
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    URLContexts.forEach { appDelegate?.forwardDeepLink($0.url) }
    super.scene(scene, openURLContexts: URLContexts)
  }

  override func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    appDelegate?.forwardUniversalLink(userActivity)
    super.scene(scene, continue: userActivity)
  }
}
