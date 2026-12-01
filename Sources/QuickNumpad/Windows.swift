import AppKit
import Combine
import NumpadCore
import SwiftUI

final class HUDPanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}
final class HUDController {
  private let panel: NSPanel = {
    let panel = HUDPanel(
      contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: true)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .floating
    panel.ignoresMouseEvents = true
    panel.hidesOnDeactivate = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    return panel
  }()
  func show<V: View>(_ view: V) {
    guard
      let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
        ?? NSScreen.main
    else { return }
    let host = NSHostingView(
      rootView: view.fixedSize().background(
        .regularMaterial, in: RoundedRectangle(cornerRadius: 14)))
    panel.contentView = host
    let size = host.fittingSize
    panel.setFrame(
      NSRect(
        x: screen.visibleFrame.midX - size.width / 2, y: screen.visibleFrame.minY + 24,
        width: size.width, height: size.height), display: true)
    panel.orderFrontRegardless()
  }
  func hide() {
    panel.orderOut(nil)
    panel.contentView = nil
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  private let model = AppModel()
  private var item: NSStatusItem!
  private let popover = NSPopover()
  private var settings: NSWindow?
  private var guide: NSWindow?
  private var observers: Set<AnyCancellable> = []
  func applicationDidFinishLaunching(_ notification: Notification) {
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item.button?.target = self
    item.button?.action = #selector(toggleMenu)
    model.showSettings = { [weak self] in self?.openSettings() }
    model.showGuide = { [weak self] in self?.openGuide() }
    popover.behavior = .transient
    popover.contentViewController = NSHostingController(rootView: MenuView(model: model))
    model.$mode.combineLatest(model.$pauseReason).sink { [weak self] mode, reason in
      let symbol: String
      if !reason.isEmpty {
        symbol = "pause.circle"
      } else {
        symbol =
          mode == .locked ? "lock.fill" : mode == .held ? "square.grid.3x3.fill" : "square.grid.3x3"
      }
      self?.item.button?.image = NSImage(
        systemSymbolName: symbol, accessibilityDescription: "QuickNumpad")
      self?.item.button?.contentTintColor = mode == .idle ? nil : .controlAccentColor
      self?.item.button?.toolTip =
        reason.isEmpty
        ? "QuickNumpad · \(mode == .locked ? "已锁定" : mode == .held ? "数字层已生效" : "待命")" : reason
    }.store(in: &observers)
    // Standard Edit actions allow native text fields to handle copy/paste in an accessory app.
    let mainMenu = NSMenu()
    let edit = NSMenu(title: "编辑")
    for (title, action, key) in [
      ("剪切", "cut:", "x"), ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
    }
    let editItem = NSMenuItem()
    editItem.submenu = edit
    mainMenu.addItem(editItem)
    NSApp.mainMenu = mainMenu
    model.start()
    if !UserDefaults.standard.bool(forKey: "completedGuide") { openGuide() }
  }
  @objc private func toggleMenu() {
    guard let button = item.button else { return }
    if popover.isShown {
      popover.performClose(nil)
    } else {
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
  }
  private func window<V: View>(_ title: String, _ view: V) -> NSWindow {
    let host = NSHostingController(rootView: view)
    let w = NSWindow(contentViewController: host)
    w.title = title
    w.styleMask = [.titled, .closable, .miniaturizable]
    w.isReleasedWhenClosed = false
    w.delegate = self
    w.center()
    return w
  }
  private func present(_ w: NSWindow) {
    popover.performClose(nil)
    NSApp.activate(ignoringOtherApps: true)
    w.makeKeyAndOrderFront(nil)
  }
  private func openSettings() {
    if settings == nil { settings = window("QuickNumpad 设置", SettingsView(model: model)) }
    present(settings!)
  }
  private func openGuide() {
    if guide == nil {
      guide = window(
        "欢迎使用 QuickNumpad",
        GuideView(model: model) { [weak self] in
          UserDefaults.standard.set(true, forKey: "completedGuide")
          self?.guide?.close()
        })
    }
    present(guide!)
  }
  func windowWillClose(_ notification: Notification) {
    if notification.object as? NSWindow === settings {
      model.endRecording()
      settings = nil
    }
    if notification.object as? NSWindow === guide { guide = nil }
  }
  func windowDidResignKey(_ notification: Notification) {
    if notification.object as? NSWindow === settings && model.recording { model.endRecording() }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if !flag { openSettings() }
    return true
  }
  func applicationWillTerminate(_ notification: Notification) { model.stop() }
}

@main
struct QuickNumpadApp {
  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
  }
}
