import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers

class MainFlutterWindow: NSWindow {
  private var timezoneChannel: FlutterMethodChannel?
  private var backupChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let messenger = flutterViewController.engine.binaryMessenger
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

    // 备份导出 / 导入用系统保存 / 打开面板（沙盒需要 user-selected read-write 权限）。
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
        let panel = NSSavePanel()
        panel.nameFieldStringValue = fileName
        panel.allowedContentTypes = [.json]
        panel.beginSheetModal(for: self) { response in
          guard response == .OK, let url = panel.url else {
            result(nil)
            return
          }
          do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            result(url.path)
          } catch {
            result(FlutterError(code: "save_failed", message: error.localizedDescription, details: nil))
          }
        }
      case "pickFile":
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .plainText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: self) { response in
          guard response == .OK, let url = panel.url else {
            result(nil)
            return
          }
          do {
            let text = try String(contentsOf: url, encoding: .utf8)
            result(text)
          } catch {
            result(FlutterError(code: "read_failed", message: error.localizedDescription, details: nil))
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    backupChannel = backup

    super.awakeFromNib()
  }
}
