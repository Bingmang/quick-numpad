import AppKit
import Carbon
import NumpadCore

final class EventTap {
  var layer = Layer()
  var suspended = true { didSet { if suspended && !oldValue { releaseKeys() } } }
  var changed: ((LayerMode) -> Void)?
  var feedback: ((Output?, Bool) -> Void)?
  var secureInput: (() -> Void)?
  private var port: CFMachPort?
  private var runSource: CFRunLoopSource?
  private let source = CGEventSource(stateID: .privateState)
  private let marker: Int64 = 0x514E_5044
  var installed: Bool { port != nil }

  func start() -> Bool {
    if installed { return true }
    let mask = [CGEventType.flagsChanged, .keyDown, .keyUp].reduce(CGEventMask(0)) {
      $0 | (1 << $1.rawValue)
    }
    let tap = CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
      eventsOfInterest: mask,
      callback: { _, type, event, context in
        let service = Unmanaged<EventTap>.fromOpaque(context!).takeUnretainedValue()
        return service.handle(type, event)
      }, userInfo: Unmanaged.passUnretained(self).toOpaque())
    guard let tap, let runSource = CFMachPortCreateRunLoopSource(nil, tap, 0) else { return false }
    port = tap
    self.runSource = runSource
    CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    return true
  }
  func stop() {
    releaseKeys()
    if let port { CFMachPortInvalidate(port) }
    if let runSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runSource, .commonModes) }
    port = nil
    runSource = nil
  }
  func releaseKeys() {
    let before = layer.mode
    for stroke in layer.releaseOutputs() {
      let event = CGEvent(keyboardEventSource: source, virtualKey: stroke.code, keyDown: false)
      event?.flags = stroke.keypad ? .maskNumericPad : []
      event?.setIntegerValueField(.eventSourceUserData, value: marker)
      event?.post(tap: .cgSessionEventTap)
    }
    if layer.mode != before { changed?(layer.mode) }
  }
  private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
    let original = Unmanaged.passUnretained(event)
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      releaseKeys()
      if let port { CGEvent.tapEnable(tap: port, enable: true) }
      return original
    }
    if event.getIntegerValueField(.eventSourceUserData) == marker { return original }
    let code = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
    if !suspended && IsSecureEventInputEnabled() { secureInput?() }
    let before = layer.mode
    let now = ProcessInfo.processInfo.systemUptime
    let action: Disposition
    switch type {
    case .keyUp: action = layer.keyUp(code)
    case .keyDown:
      let repeating = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
      if suspended {
        action = layer.pausedKeyDown(code, repeating: repeating)
      } else {
        action = layer.keyDown(code, flags: event.flags, repeating: repeating, now: now)
        if layer.lastOutput != nil || layer.blocked { feedback?(layer.lastOutput, layer.blocked) }
      }
    case .flagsChanged where !suspended:
      layer.flagsChanged(code: code, flags: event.flags, now: now)
      action = .pass  // Keep unmapped Option combinations and normal shortcuts intact.
    default: return original
    }
    if before != layer.mode { changed?(layer.mode) }
    switch action {
    case .pass: return original
    case .swallow: return nil
    case .translate(let stroke):
      // A fresh keyboard event has no cached Unicode text from the physical letter.
      guard
        let result = CGEvent(
          keyboardEventSource: source, virtualKey: stroke.code, keyDown: type == .keyDown)
      else { return original }
      result.flags = stroke.keypad ? .maskNumericPad : []
      result.timestamp = event.timestamp
      result.setIntegerValueField(
        .keyboardEventAutorepeat, value: event.getIntegerValueField(.keyboardEventAutorepeat))
      return .passRetained(result)
    }
  }
}
