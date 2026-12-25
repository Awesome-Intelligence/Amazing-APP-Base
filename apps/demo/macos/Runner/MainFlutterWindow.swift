import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var timezoneChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // 给 Dart 侧提醒调度提供 IANA 时区标识（DST 规则靠它算对）。
    let channel = FlutterMethodChannel(
      name: "demo/timezone",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "getLocalTimezone" {
        result(TimeZone.current.identifier)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    timezoneChannel = channel

    super.awakeFromNib()
  }
}
