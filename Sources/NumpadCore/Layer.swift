import CoreGraphics

public enum LayerMode { case idle, held, locked }
public enum Disposition: Equatable {
  case pass, swallow
  case translate(Stroke)
}

/// Main-run-loop state. Only intercepted physical keys need a release entry.
public struct Layer {
  public private(set) var mode = LayerMode.idle
  public private(set) var lastOutput: Output?
  public private(set) var blocked = false
  private var profile = Profile()
  private var bindings: [UInt16: (Output, Stroke)] = [:]
  private var activeKeys: [UInt16: Disposition] = [:]
  private var triggerHeld = false
  private var tapStart: Double?
  private var previousTap: Double?
  private var lastActivity = 0.0

  public init(_ profile: Profile = Profile()) { configure(profile) }
  public mutating func configure(_ profile: Profile) {
    cancelMode()
    self.profile = profile
    bindings.removeAll()
    for output in Output.allCases
    where profile.operatorsEnabled || !Output.operators.contains(output) {
      if let code = profile.mapping[output.rawValue] {
        bindings[code] = (output, output.stroke(mainDigits: profile.mainDigits))
      }
    }
  }
  public mutating func cancelMode() {
    mode = .idle
    triggerHeld = false
    previousTap = nil
    tapStart = nil
    lastOutput = nil
    blocked = false
  }
  public mutating func toggleLock(now: Double) {
    let shouldLock = profile.enabled && profile.lockEnabled && mode != .locked
    cancelMode()
    mode = shouldLock ? .locked : .idle
    lastActivity = now
  }
  public mutating func expire(now: Double) -> Bool {
    guard mode == .locked, profile.idleSeconds > 0,
      now - lastActivity >= Double(profile.idleSeconds)
    else { return false }
    cancelMode()
    return true
  }
  public mutating func flagsChanged(code: UInt16, flags: CGEventFlags, now: Double) {
    if mode == .locked { lastActivity = now }
    guard profile.enabled, code == profile.trigger.code else {
      previousTap = nil
      tapStart = nil
      return
    }
    let trigger = profile.trigger
    let down = flags.rawValue & trigger.sideMask != 0
    guard down != triggerHeld else { return }
    triggerHeld = down
    if down {
      tapStart = permitsMapping(flags) ? now : nil
      if mode != .locked { mode = .held }
    } else {
      if mode == .held { mode = .idle }
      if let start = tapStart, now - start < 0.35, profile.lockEnabled, profile.doubleTap {
        if let previousTap, start - previousTap < 0.35 {
          toggleLock(now: now)
        } else {
          previousTap = start
        }
      } else {
        previousTap = nil
      }
      tapStart = nil
    }
  }
  private func permitsMapping(_ flags: CGEventFlags) -> Bool {
    var modifiers = flags.intersection(shortcutModifiers)
    if triggerHeld && flags.rawValue & profile.trigger.oppositeMask == 0 {
      modifiers.remove(profile.trigger.flag)
    }
    return modifiers.isEmpty
  }
  public mutating func keyUp(_ code: UInt16) -> Disposition {
    activeKeys.removeValue(forKey: code) ?? .pass
  }
  public mutating func pausedKeyDown(_ code: UInt16, repeating: Bool) -> Disposition {
    if repeating { return activeKeys[code] ?? .pass }
    activeKeys.removeValue(forKey: code)
    return .pass
  }
  public mutating func keyDown(_ code: UInt16, flags: CGEventFlags, repeating: Bool, now: Double)
    -> Disposition
  {
    lastOutput = nil
    blocked = false
    tapStart = nil
    previousTap = nil
    if mode == .locked { lastActivity = now }
    // A repeat keeps the decision made on the original down, including a passthrough.
    if repeating { return activeKeys[code] ?? .pass }
    activeKeys.removeValue(forKey: code)
    guard profile.enabled else { return .pass }
    let action: Disposition
    if profile.lockEnabled, code == profile.shortcut.code,
      flags.intersection(shortcutModifiers).rawValue == profile.shortcut.modifiers
    {
      toggleLock(now: now)
      action = .swallow
    } else if mode == .locked && code == 53 && permitsMapping(flags) {
      cancelMode()
      action = .swallow
    } else if mode != .idle && permitsMapping(flags) {
      if let (output, stroke) = bindings[code] {
        lastOutput = output
        action = .translate(stroke)
      } else if mode == .locked, KeyTable.labels[code] != nil, profile.unmapped != .pass {
        if profile.unmapped == .exit {
          cancelMode()
          return .pass
        }
        blocked = true
        action = .swallow
      } else {
        return .pass
      }
    } else {
      return .pass
    }
    activeKeys[code] = action
    return action
  }
  /// Balance synthetic downs before losing the event stream. Suppress their later physical ups.
  public mutating func releaseOutputs() -> [Stroke] {
    var releases: [Stroke] = []
    for (code, decision) in activeKeys {
      if case .translate(let stroke) = decision {
        releases.append(stroke)
        activeKeys[code] = .swallow
      }
    }
    cancelMode()
    return releases
  }
}
