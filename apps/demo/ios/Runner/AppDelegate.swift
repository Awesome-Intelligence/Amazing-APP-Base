import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var timezoneChannel: FlutterMethodChannel?
  private var backupChannel: FlutterMethodChannel?
  private var accessibilityChannel: FlutterMethodChannel?
  private var pickResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    // 给 Dart 侧提醒调度提供 IANA 时区标识（DST 规则靠它算对）。
    let channel = FlutterMethodChannel(
      name: "demo/timezone",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "getLocalTimezone" {
        result(TimeZone.current.identifier)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    timezoneChannel = channel

    // 备份导出走系统分享（可存到文件），导入走文档选择器。
    let backup = FlutterMethodChannel(name: "demo/backup", binaryMessenger: messenger)
    backup.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "unavailable", message: nil, details: nil))
        return
      }
      switch call.method {
      case "saveFile":
        guard let args = call.arguments as? [String: Any],
              let fileName = args["fileName"] as? String,
              let content = args["content"] as? String else {
          result(FlutterError(code: "bad_args", message: "缺少 fileName/content", details: nil))
          return
        }
        self.saveBackupFile(fileName: fileName, content: content, result: result)
      case "pickFile":
        self.pickBackupFile(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    backupChannel = backup

    // 「降低透明度（Reduce Transparency）」Flutter 的 MediaQuery 没有对应字段，
    // 经原生通道读取 UIAccessibility；Dart 侧在启动/回到前台时刷新。
    let accessibility = FlutterMethodChannel(
      name: "demo/accessibility",
      binaryMessenger: messenger
    )
    accessibility.setMethodCallHandler { call, result in
      if call.method == "isReduceTransparencyEnabled" {
        result(UIAccessibility.isReduceTransparencyEnabled)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    accessibilityChannel = accessibility
  }

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap { $0.windows }
    guard let window = windows.first(where: { $0.isKeyWindow }) ?? windows.first else {
      return nil
    }
    var top = window.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  private func saveBackupFile(fileName: String, content: String, result: @escaping FlutterResult) {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
    do {
      try content.write(to: url, atomically: true, encoding: .utf8)
    } catch {
      result(FlutterError(code: "save_failed", message: error.localizedDescription, details: nil))
      return
    }
    guard let presenter = topViewController() else {
      result(nil)
      return
    }
    let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    activity.completionWithItemsHandler = { _, completed, _, _ in
      DispatchQueue.main.async {
        result(completed ? url.lastPathComponent : nil)
      }
    }
    if let popover = activity.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(
        x: presenter.view.bounds.midX,
        y: presenter.view.bounds.midY,
        width: 0,
        height: 0
      )
      popover.permittedArrowDirections = []
    }
    presenter.present(activity, animated: true)
  }

  private func pickBackupFile(result: @escaping FlutterResult) {
    guard let presenter = topViewController() else {
      result(nil)
      return
    }
    pickResult = result
    let picker = UIDocumentPickerViewController(
      forOpeningContentTypes: [.json, .plainText],
      asCopy: true
    )
    picker.delegate = self
    presenter.present(picker, animated: true)
  }
}

extension AppDelegate: UIDocumentPickerDelegate {
  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    guard let result = pickResult else { return }
    pickResult = nil
    guard let url = urls.first else {
      result(nil)
      return
    }
    let scoped = url.startAccessingSecurityScopedResource()
    defer {
      if scoped { url.stopAccessingSecurityScopedResource() }
    }
    do {
      let text = try String(contentsOf: url, encoding: .utf8)
      result(text)
    } catch {
      result(FlutterError(code: "read_failed", message: error.localizedDescription, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pickResult?(nil)
    pickResult = nil
  }
}
