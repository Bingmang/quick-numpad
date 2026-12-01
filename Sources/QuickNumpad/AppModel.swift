import AppKit
import ApplicationServices
import Carbon
import NumpadCore
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

final class AppModel: ObservableObject {
  @Published var profile: Profile { didSet { applyProfile() } }
  @Published private(set) var mode = LayerMode.idle
  @Published private(set) var trusted = false
  @Published private(set) var pauseReason = ""
  @Published private(set) var listening = false
  @Published var message = ""
  @Published var recording = false
  @Published var flash: Output?
  @Published var blocked = false
  @Published var login = SMAppService.mainApp.status
  var showSettings: (() -> Void)?
  var showGuide: (() -> Void)?
  let tap = EventTap()
  private let hud = HUDController()
  private let configURL: URL
  private var timer: Timer?
  private var observers: [NSObjectProtocol] = []
  private var frontID = ""
  private var sleeping = false
  private var monitor: Any?
  private var flashReset: DispatchWorkItem?
  private var hudWork: DispatchWorkItem?
  private var recordingKeys: Set<UInt16> = []
  private var recordKey: ((NSEvent) -> Void)?

  init() {
    configURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("QuickNumpad/profile.json")
    do {
      profile = try JSONDecoder().decode(Profile.self, from: Data(contentsOf: configURL))
    } catch {
      profile = Profile()
      if FileManager.default.fileExists(atPath: configURL.path) {
        message = "配置读取失败，已使用默认键位。\(error.localizedDescription)"
      }
    }
    tap.layer.configure(profile)
    tap.changed = { [weak self] mode in self?.setMode(mode) }
    tap.feedback = { [weak self] output, blocked in self?.showFeedback(output, blocked) }
    tap.secureInput = { [weak self] in self?.updateAvailability() }
  }
  var status: String {
    if !pauseReason.isEmpty { return pauseReason }
    switch mode {
    case .idle: return "按住\(profile.trigger.rawValue) 输入数字"
    case .held: return "数字层已生效"
    case .locked: return "数字模式已锁定，按 Esc 退出"
    }
  }
  func start() {
    let workspace = NSWorkspace.shared
    frontID = workspace.frontmostApplication?.bundleIdentifier ?? ""
    for name in [
      NSWorkspace.didActivateApplicationNotification, NSWorkspace.willSleepNotification,
      NSWorkspace.didWakeNotification, NSWorkspace.sessionDidResignActiveNotification,
      NSWorkspace.sessionDidBecomeActiveNotification,
    ] {
      observers.append(
        workspace.notificationCenter.addObserver(forName: name, object: nil, queue: .main) {
          [weak self] note in
          guard let self else { return }
          if name == NSWorkspace.didActivateApplicationNotification {
            frontID =
              (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
              .bundleIdentifier ?? ""
            if frontID != Bundle.main.bundleIdentifier && recording { endRecording() }
          } else {
            sleeping =
              name == NSWorkspace.willSleepNotification
              || name == NSWorkspace.sessionDidResignActiveNotification
          }
          updateAvailability()
        })
    }
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) {
      [weak self] event in
      guard let self else { return event }
      if event.type == .keyUp, recordingKeys.remove(event.keyCode) != nil { return nil }
      if event.type == .keyDown {
        if event.isARepeat, recordingKeys.contains(event.keyCode) { return nil }
        if !event.isARepeat { recordingKeys.remove(event.keyCode) }
      }
      guard recording, let recordKey else { return event }
      if event.type == .keyDown {
        recordingKeys.insert(event.keyCode)
        if !event.isARepeat { recordKey(event) }
      } else if event.type == .flagsChanged {
        recordKey(event)
      }
      return nil
    }
    refresh()
    let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
    self.timer = timer
    RunLoop.main.add(timer, forMode: .common)
  }
  func stop() {
    timer?.invalidate()
    tap.stop()
    hud.hide()
    for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    if let monitor { NSEvent.removeMonitor(monitor) }
  }
  private func refresh() {
    let authorized = AXIsProcessTrusted()
    if trusted != authorized { trusted = authorized }
    if trusted && profile.enabled && !tap.installed { _ = tap.start() }
    if !trusted && tap.installed { tap.stop() }
    if listening != tap.installed { listening = tap.installed }
    updateAvailability()
    if tap.layer.expire(now: ProcessInfo.processInfo.systemUptime) {
      setMode(.idle)
      showNotice("数字模式已自动退出")
    }
    let status = SMAppService.mainApp.status
    if status != login { login = status }
  }
  private func updateAvailability() {
    let reason: String
    if !profile.enabled {
      reason = "已暂停"
    } else if !trusted {
      reason = "需要辅助功能权限"
    } else if !listening {
      reason = "无法连接键盘事件，请检查输入监控权限"
    } else if recording {
      reason = "正在录制键位"
    } else if sleeping {
      reason = "会话已暂停"
    } else if IsSecureEventInputEnabled() {
      reason = "安全输入中，数字层已暂停"
    } else if profile.exclusions.contains(frontID) {
      reason = "当前应用已排除"
    } else {
      reason = ""
    }
    tap.suspended = !reason.isEmpty
    if pauseReason != reason { pauseReason = reason }
  }
  private func applyProfile() {
    tap.layer.configure(profile)
    setMode(.idle)
    refresh()
    do {
      try FileManager.default.createDirectory(
        at: configURL.deletingLastPathComponent(), withIntermediateDirectories: true)
      try JSONEncoder().encode(profile).write(to: configURL, options: .atomic)
    } catch { message = "保存配置失败。\(error.localizedDescription)" }
  }
  func beginRecording(_ handler: @escaping (NSEvent) -> Void) {
    recording = true
    recordKey = handler
    updateAvailability()
  }
  func endRecording() {
    recording = false
    recordKey = nil
    updateAvailability()
  }
  func toggleLock() {
    guard !tap.suspended && profile.lockEnabled else { return }
    tap.layer.toggleLock(now: ProcessInfo.processInfo.systemUptime)
    setMode(tap.layer.mode)
  }
  private func setMode(_ mode: LayerMode) {
    self.mode = mode
    hudWork?.cancel()
    hud.hide()
    guard mode == .locked || (mode == .held && profile.showHUD) else { return }
    let work = DispatchWorkItem { [weak self] in
      guard let self, self.mode == mode else { return }
      if mode == .locked {
        hud.show(LockBanner(model: self))
      } else {
        hud.show(PadView(model: self).padding(12))
      }
    }
    hudWork = work
    let delay = mode == .locked ? 0 : profile.hudDelayMs
    DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delay), execute: work)
  }
  private func showNotice(_ text: String) {
    hud.show(Text(text).padding(12))
    let work = DispatchWorkItem { [weak self] in self?.hud.hide() }
    hudWork = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
  }
  private func showFeedback(_ output: Output?, _ blocked: Bool) {
    guard mode == .locked || profile.showHUD else { return }
    flashReset?.cancel()
    flash = output
    self.blocked = blocked
    let work = DispatchWorkItem { [weak self] in
      self?.flash = nil
      self?.blocked = false
    }
    flashReset = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.14, execute: work)
  }
  func permissions() {
    if !trusted {
      _ = AXIsProcessTrustedWithOptions(
        [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }
    if trusted && !listening && profile.enabled && !CGPreflightListenEventAccess() {
      _ = CGRequestListenEventAccess()
    }
    let pane =
      trusted && !listening && profile.enabled ? "Privacy_ListenEvent" : "Privacy_Accessibility"
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
      NSWorkspace.shared.open(url)
    }
  }
  func setLogin(_ on: Bool) {
    do {
      if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
      login = SMAppService.mainApp.status
      if login == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    } catch { message = "登录项设置失败。请将应用移入「应用程序」后重试。\n\(error.localizedDescription)" }
  }
  func addExclusion() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.applicationBundle]
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    panel.canChooseDirectories = false
    guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier,
      !profile.exclusions.contains(id)
    else { return }
    profile.exclusions.append(id)
  }
}
