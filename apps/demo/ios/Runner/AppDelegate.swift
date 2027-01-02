import AVFoundation
import Flutter
import MediaPlayer
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var timezoneChannel: FlutterMethodChannel?
  private var backupChannel: FlutterMethodChannel?
  private var accessibilityChannel: FlutterMethodChannel?
  private var pickResult: FlutterResult?

  // 系统朗读（kit/tts 通道）：整答朗读（speak/stop）+ 播客级队列（engine.*）。
  private var ttsChannel: FlutterMethodChannel?
  private var speechSynthesizer: AVSpeechSynthesizer?
  private var ttsConfigured = false
  private var ttsUtteranceIndices: [ObjectIdentifier: Int] = [:]
  private var ttsUtteranceStartOffsets: [ObjectIdentifier: Int] = [:]
  private var ttsActiveGeneration = 0
  private var ttsEngineRate: Float = 0.5
  // 用户档位名义倍速（0.75/1/1.25/1.5/2）：Now Playing rate 与 now_playing 日志用它
  // （ttsEngineRate 是按校准表换算后的引擎参数，不是真实倍速）。
  private var ttsRateMultiplier: Double = 1.0
  private var ttsTitle = ""
  private var ttsEstimatedDurationMs = 0
  private var ttsCancelledUtterances: Set<ObjectIdentifier> = []
  // startPaused 入队的待播句：不立即 synth.speak（避免先起音），等 resume 才入队发声。
  private var ttsPendingPausedUtterances: [AVSpeechUtterance]?
  private var ttsPausedByInterruption = false
  private var ttsNowPlayingBaseMs = 0
  private var ttsNowPlayingStartedAt: Date?
  private var ttsNowPlayingTimer: Timer?
  private var ttsLegacyResult: FlutterResult?
  private var ttsLegacyUtterance: AVSpeechUtterance?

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

    // 系统朗读（底座 kit/tts 通道）：speak/stop 兼容整答朗读；engine.* 是
    // 播客级逐句队列（AVSpeechSynthesizer 队列 / 音频会话 / Now Playing /
    // 远程控制 / 打断与耳机拔出处理）。
    let tts = FlutterMethodChannel(name: "kit/tts", binaryMessenger: messenger)
    tts.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "unavailable", message: nil, details: nil))
        return
      }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "speak":
        self.ttsLegacySpeak(
          text: args["text"] as? String ?? "",
          language: args["language"] as? String,
          result: result
        )
      case "stop":
        self.ttsLegacyStop()
        result(nil)
      case "engine.listVoices":
        result(self.ttsListVoices())
      case "engine.queue":
        self.ttsHandleQueue(args, result: result)
      case "engine.pause":
        self.ttsEnginePause(result: result)
      case "engine.resume":
        self.ttsEngineResume(result: result)
      case "engine.stop":
        self.ttsEngineStop()
        result(nil)
      case "engine.setRate":
        if let rate = args["rate"] as? Double { self.ttsEngineRate = Float(rate) }
        if let preset = args["ratePreset"] as? String {
          self.ttsRateMultiplier = Self.rateMultiplier(forPreset: preset)
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    ttsChannel = tts
    setupTtsIfNeeded()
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

// MARK: - 系统朗读（kit/tts：整答朗读 + 播客级逐句队列）

extension AppDelegate: AVSpeechSynthesizerDelegate {
  private func ensureSynthesizer() -> AVSpeechSynthesizer {
    if let existing = speechSynthesizer { return existing }
    let synth = AVSpeechSynthesizer()
    synth.delegate = self
    speechSynthesizer = synth
    return synth
  }

  private func setupTtsIfNeeded() {
    guard !ttsConfigured else { return }
    ttsConfigured = true
    let session = AVAudioSession.sharedInstance()
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleAudioInterruption(_:)),
      name: AVAudioSession.interruptionNotification,
      object: session
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleRouteChange(_:)),
      name: AVAudioSession.routeChangeNotification,
      object: session
    )
    let center = MPRemoteCommandCenter.shared()
    center.playCommand.addTarget(self, action: #selector(handleRemotePlay(_:)))
    center.pauseCommand.addTarget(self, action: #selector(handleRemotePause(_:)))
    center.togglePlayPauseCommand.addTarget(self, action: #selector(handleRemoteToggle(_:)))
    center.nextTrackCommand.addTarget(self, action: #selector(handleRemoteNext(_:)))
    center.previousTrackCommand.addTarget(self, action: #selector(handleRemotePrevious(_:)))
    center.changePlaybackPositionCommand.addTarget(self, action: #selector(handleRemoteSeek(_:)))
    for command in [
      center.playCommand,
      center.pauseCommand,
      center.togglePlayPauseCommand,
      center.nextTrackCommand,
      center.previousTrackCommand,
      center.changePlaybackPositionCommand,
    ] {
      command.isEnabled = true
    }
  }

  private func configureAudioSessionForPlayback() {
    let session = AVAudioSession.sharedInstance()
    do {
      try session.setCategory(.playback, mode: .spokenAudio, options: [])
      try session.setActive(true)
    } catch {
      sendTtsEvent([
        "type": "error",
        "generation": ttsActiveGeneration,
        "code": "audio_session_failed",
        "message": error.localizedDescription,
      ])
    }
  }

  private func sendTtsEvent(_ payload: [String: Any]) {
    if Thread.isMainThread {
      ttsChannel?.invokeMethod("event", arguments: payload)
    } else {
      DispatchQueue.main.async { [weak self] in
        self?.ttsChannel?.invokeMethod("event", arguments: payload)
      }
    }
  }

  private func ttsListVoices() -> [[String: Any]] {
    return AVSpeechSynthesisVoice.speechVoices().map { voice in
      let quality: String
      switch voice.quality.rawValue {
      case 2: quality = "enhanced"
      case 3...: quality = "premium"
      default: quality = "compact"
      }
      return [
        "id": voice.identifier,
        "name": voice.name,
        "languageTag": voice.language,
        "quality": quality,
        "isOffline": true,
      ]
    }
  }

  /// 档位枚举名（`x075`/`x100`/`x125`/`x150`/`x200`）→ 名义倍速。
  private static func rateMultiplier(forPreset preset: String) -> Double {
    switch preset {
    case "x075": return 0.75
    case "x100": return 1.0
    case "x125": return 1.25
    case "x150": return 1.5
    case "x200": return 2.0
    default: return 1.0
    }
  }

  private func ttsHandleQueue(_ args: [String: Any], result: @escaping FlutterResult) {
    let items = args["items"] as? [[String: Any]] ?? []
    let playable = items.filter { ($0["text"] as? String)?.isEmpty == false }
    if playable.isEmpty {
      result(FlutterError(code: "text_empty", message: "empty queue", details: nil))
      return
    }
    let synth = ensureSynthesizer()
    configureAudioSessionForPlayback()
    // 同一时刻只有一个队列：停掉旧队列（旧句 id 不在新表里，迟到的回调被忽略）。
    ttsUtteranceIndices.removeAll()
    ttsUtteranceStartOffsets.removeAll()
    ttsCancelledUtterances.removeAll()
    ttsPendingPausedUtterances = nil
    if synth.isSpeaking || synth.isPaused {
      synth.stopSpeaking(at: .immediate)
    }
    ttsActiveGeneration = args["generation"] as? Int ?? 0
    if let rate = args["rate"] as? Double { ttsEngineRate = Float(rate) }
    if let preset = args["ratePreset"] as? String {
      ttsRateMultiplier = Self.rateMultiplier(forPreset: preset)
    }
    let startPaused = args["startPaused"] as? Bool ?? false
    ttsTitle = args["title"] as? String ?? ""
    ttsEstimatedDurationMs = args["estimatedDurationMs"] as? Int ?? 0
    ttsPausedByInterruption = false
    let language = args["language"] as? String ?? ""
    let voiceId = args["voiceId"] as? String ?? ""
    let preferredVoice: AVSpeechSynthesisVoice? = {
      if !voiceId.isEmpty, let byId = AVSpeechSynthesisVoice(identifier: voiceId) {
        return byId
      }
      if !language.isEmpty {
        return AVSpeechSynthesisVoice(language: language)
      }
      return nil
    }()
    var builtUtterances: [AVSpeechUtterance] = []
    for item in playable {
      guard let text = item["text"] as? String else { continue }
      let index = item["index"] as? Int ?? 0
      let postDelayMs = item["postDelayMs"] as? Int ?? 0
      let startOffsetMs = item["startOffsetMs"] as? Int ?? 0
      let utterance = AVSpeechUtterance(string: text)
      if let voice = preferredVoice { utterance.voice = voice }
      utterance.rate = ttsEngineRate
      // 句间/段落停顿：postUtteranceDelay 补齐停顿层次（spike：系统停顿偏平）。
      utterance.postUtteranceDelay = TimeInterval(max(0, postDelayMs)) / 1000.0
      let id = ObjectIdentifier(utterance)
      ttsUtteranceIndices[id] = index
      ttsUtteranceStartOffsets[id] = startOffsetMs
      builtUtterances.append(utterance)
    }
    ttsNowPlayingBaseMs = playable.first?["startOffsetMs"] as? Int ?? 0
    if startPaused {
      // 暂停态入队（暂停中切倍速 / 暂停态重建）：不立即 synth.speak——实测
      // speak 后立即 pauseSpeaking 仍会触发 didStart（可能先起音）；改为暂存
      // 待播句，等 engine.resume 才真正入队发声，期间零回调零起音。
      ttsPendingPausedUtterances = builtUtterances
      ttsNowPlayingStartedAt = nil
      refreshNowPlaying(rate: 0.0)
    } else {
      for utterance in builtUtterances { synth.speak(utterance) }
      startNowPlayingClock()
      refreshNowPlaying(rate: ttsRateMultiplier)
    }
    result(nil)
  }

  private func ttsEnginePause(result: @escaping FlutterResult) {
    let synth = speechSynthesizer
    if let synth = synth, synth.isSpeaking {
      synth.pauseSpeaking(at: .immediate)
    }
    pauseNowPlayingClock()
    result(nil)
  }

  private func ttsEngineResume(result: @escaping FlutterResult) {
    let synth = speechSynthesizer
    if let pending = ttsPendingPausedUtterances, let synth = synth {
      // startPaused 暂存的待播句：恢复时才真正入队发声。
      ttsPendingPausedUtterances = nil
      try? AVAudioSession.sharedInstance().setActive(true)
      for utterance in pending {
        synth.speak(utterance)
      }
    } else if let synth = synth, synth.isPaused {
      try? AVAudioSession.sharedInstance().setActive(true)
      synth.continueSpeaking()
    }
    if ttsNowPlayingStartedAt == nil {
      ttsNowPlayingStartedAt = Date()
    }
    refreshNowPlaying(rate: ttsRateMultiplier)
    result(nil)
  }

  private func ttsEngineStop() {
    ttsUtteranceIndices.removeAll()
    ttsUtteranceStartOffsets.removeAll()
    ttsCancelledUtterances.removeAll()
    ttsPendingPausedUtterances = nil
    ttsPausedByInterruption = false
    stopNowPlayingClock(clearInfo: true)
    if let synth = speechSynthesizer, synth.isSpeaking || synth.isPaused {
      synth.stopSpeaking(at: .immediate)
    }
  }

  // MARK: 整答朗读（旧 speak/stop 协议，行为保持不变）

  private func ttsLegacySpeak(text: String, language: String?, result: @escaping FlutterResult) {
    if text.isEmpty {
      result(nil)
      return
    }
    let synth = ensureSynthesizer()
    finishLegacySpeech()
    ttsUtteranceIndices.removeAll()
    ttsCancelledUtterances.removeAll()
    ttsPendingPausedUtterances = nil
    if synth.isSpeaking || synth.isPaused {
      ttsLegacyUtterance = nil
      synth.stopSpeaking(at: .immediate)
    }
    let utterance = AVSpeechUtterance(string: text)
    if let language = language, !language.isEmpty,
       let voice = AVSpeechSynthesisVoice(language: language) {
      utterance.voice = voice
    }
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate
    ttsLegacyUtterance = utterance
    ttsLegacyResult = result
    configureAudioSessionForPlayback()
    synth.speak(utterance)
  }

  private func finishLegacySpeech() {
    if let pending = ttsLegacyResult {
      ttsLegacyResult = nil
      pending(nil)
    }
    ttsLegacyUtterance = nil
  }

  private func ttsLegacyStop() {
    ttsLegacyUtterance = nil
    finishLegacySpeech()
    if let synth = speechSynthesizer, synth.isSpeaking || synth.isPaused {
      synth.stopSpeaking(at: .immediate)
    }
  }

  // MARK: Now Playing（标题 / 时长预估 / elapsed 估算）

  private func startNowPlayingClock() {
    ttsNowPlayingStartedAt = Date()
    ttsNowPlayingTimer?.invalidate()
    ttsNowPlayingTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
      guard let self = self else { return }
      self.refreshNowPlaying(rate: self.ttsNowPlayingStartedAt == nil ? 0.0 : self.ttsRateMultiplier)
    }
  }

  private func pauseNowPlayingClock() {
    if let started = ttsNowPlayingStartedAt {
      ttsNowPlayingBaseMs += Int(Date().timeIntervalSince(started) * 1000.0)
      ttsNowPlayingStartedAt = nil
    }
    refreshNowPlaying(rate: 0.0)
  }

  private func stopNowPlayingClock(clearInfo: Bool) {
    ttsNowPlayingTimer?.invalidate()
    ttsNowPlayingTimer = nil
    ttsNowPlayingStartedAt = nil
    if clearInfo {
      MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }
  }

  private func currentElapsedMs() -> Int {
    if let started = ttsNowPlayingStartedAt {
      return ttsNowPlayingBaseMs + Int(Date().timeIntervalSince(started) * 1000.0)
    }
    return ttsNowPlayingBaseMs
  }

  private func refreshNowPlaying(rate: Double) {
    var info: [String: Any] = [
      MPMediaItemPropertyTitle: ttsTitle.isEmpty ? "Podcast" : ttsTitle,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(currentElapsedMs()) / 1000.0,
      MPNowPlayingInfoPropertyPlaybackRate: rate,
    ]
    if ttsEstimatedDurationMs > 0 {
      info[MPMediaItemPropertyPlaybackDuration] = Double(ttsEstimatedDurationMs) / 1000.0
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  // MARK: 打断 / 耳机拔出

  @objc private func handleAudioInterruption(_ note: Notification) {
    guard let info = note.userInfo,
          let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
          let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
    if type == .began {
      // 只有确由在播触发才记「打断暂停」并暂停：用户已手动暂停时不得置位，
      // 否则打断结束带 shouldResume 时原生会自行续播，而界面仍是暂停。
      let didPausePlaying = speechSynthesizer?.isSpeaking ?? false
      if didPausePlaying {
        ttsPausedByInterruption = true
        speechSynthesizer?.pauseSpeaking(at: .immediate)
        pauseNowPlayingClock()
      }
      sendTtsEvent(["type": "interruptionBegan", "generation": ttsActiveGeneration])
    } else if type == .ended {
      let rawOptions = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
      let shouldResume = AVAudioSession.InterruptionOptions(rawValue: rawOptions).contains(.shouldResume)
      if shouldResume, ttsPausedByInterruption,
         let synth = speechSynthesizer, synth.isPaused {
        try? AVAudioSession.sharedInstance().setActive(true)
        synth.continueSpeaking()
        ttsNowPlayingStartedAt = Date()
        refreshNowPlaying(rate: ttsRateMultiplier)
      }
      ttsPausedByInterruption = false
      sendTtsEvent([
        "type": "interruptionEnded",
        "generation": ttsActiveGeneration,
        "shouldResume": shouldResume,
      ])
    }
  }

  @objc private func handleRouteChange(_ note: Notification) {
    guard let rawReason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
          let reason = AVAudioSession.RouteChangeReason(rawValue: rawReason) else { return }
    // 耳机拔出：暂停，不自动恢复（符合系统音乐/播客惯例）。
    if reason == .oldDeviceUnavailable {
      if let synth = speechSynthesizer, synth.isSpeaking {
        synth.pauseSpeaking(at: .immediate)
      }
      pauseNowPlayingClock()
      sendTtsEvent(["type": "routeUnavailable", "generation": ttsActiveGeneration])
    }
  }

  // MARK: 远程控制（锁屏 / 控制中心 / 耳机线控）

  private func sendRemote(_ command: String, positionMs: Int? = nil) {
    var payload: [String: Any] = ["type": "remote", "command": command]
    if let positionMs = positionMs { payload["positionMs"] = positionMs }
    sendTtsEvent(payload)
  }

  @objc private func handleRemotePlay(_ event: MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
    sendRemote("play")
    return .success
  }

  @objc private func handleRemotePause(_ event: MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
    sendRemote("pause")
    return .success
  }

  @objc private func handleRemoteToggle(_ event: MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
    sendRemote("toggle")
    return .success
  }

  @objc private func handleRemoteNext(_ event: MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
    sendRemote("next")
    return .success
  }

  @objc private func handleRemotePrevious(_ event: MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
    sendRemote("previous")
    return .success
  }

  @objc private func handleRemoteSeek(_ event: MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
    if let seek = event as? MPChangePlaybackPositionCommandEvent {
      sendRemote("seek", positionMs: Int(seek.positionTime * 1000.0))
      return .success
    }
    return .commandFailed
  }

  // MARK: AVSpeechSynthesizerDelegate

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
    if utterance === ttsLegacyUtterance { return }
    let id = ObjectIdentifier(utterance)
    guard let index = ttsUtteranceIndices[id] else { return }
    sendTtsEvent(["type": "start", "generation": ttsActiveGeneration, "index": index])
    if let startOffset = ttsUtteranceStartOffsets[id] {
      ttsNowPlayingBaseMs = startOffset
      ttsNowPlayingStartedAt = Date()
      refreshNowPlaying(rate: ttsRateMultiplier)
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    if utterance === ttsLegacyUtterance {
      finishLegacySpeech()
      return
    }
    let id = ObjectIdentifier(utterance)
    guard let index = ttsUtteranceIndices[id] else { return }
    // 坑 1：cancel 是终态。cancel 时已从表里移除；这里再兜一道，抑制后续 finish。
    if ttsCancelledUtterances.contains(id) {
      ttsUtteranceIndices.removeValue(forKey: id)
      return
    }
    ttsUtteranceIndices.removeValue(forKey: id)
    ttsUtteranceStartOffsets.removeValue(forKey: id)
    sendTtsEvent(["type": "finish", "generation": ttsActiveGeneration, "index": index])
    if ttsUtteranceIndices.isEmpty {
      sendTtsEvent(["type": "queueDone", "generation": ttsActiveGeneration])
      stopNowPlayingClock(clearInfo: false)
      refreshNowPlaying(rate: 0.0)
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    if utterance === ttsLegacyUtterance {
      finishLegacySpeech()
      return
    }
    let id = ObjectIdentifier(utterance)
    guard let index = ttsUtteranceIndices[id] else { return }
    if ttsCancelledUtterances.contains(id) { return }
    ttsCancelledUtterances.insert(id)
    ttsUtteranceIndices.removeValue(forKey: id)
    ttsUtteranceStartOffsets.removeValue(forKey: id)
    sendTtsEvent(["type": "cancel", "generation": ttsActiveGeneration, "index": index])
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didPause utterance: AVSpeechUtterance) {
    if utterance === ttsLegacyUtterance { return }
    // 坑 2：系统 pause 回调会对当前句 + 所有排队句都触发；原样上报，
    // Dart 侧 TtsRawCallbackGate 不采信、当前句只认 didStart。
    let id = ObjectIdentifier(utterance)
    guard let index = ttsUtteranceIndices[id] else { return }
    sendTtsEvent(["type": "pause", "generation": ttsActiveGeneration, "index": index])
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didContinue utterance: AVSpeechUtterance) {
    // 续播不改句子，无需额外事件。
  }

  func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer,
    willSpeakRangeOfSpeechString characterRange: NSRange,
    utterance: AVSpeechUtterance
  ) {
    if utterance === ttsLegacyUtterance { return }
    let id = ObjectIdentifier(utterance)
    guard let index = ttsUtteranceIndices[id] else { return }
    sendTtsEvent([
      "type": "word",
      "generation": ttsActiveGeneration,
      "index": index,
      "start": characterRange.location,
      "end": characterRange.location + characterRange.length,
    ])
  }
}
