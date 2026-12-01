import CoreGraphics
import Foundation

public enum KeyTable {
  // ANSI physical positions, independent of the selected input source.
  public static let rows: [[UInt16]] = [
    [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24],
    [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42],
    [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39],
    [6, 7, 8, 9, 11, 45, 46, 43, 47, 44],
  ]
  public static let labels: [UInt16: String] = {
    let names = ["`1234567890-=", "QWERTYUIOP[]\\", "ASDFGHJKL;'", "ZXCVBNM,./"]
    var labels: [UInt16: String] = [49: "空格", 36: "Return"]
    for (row, name) in zip(rows, names) {
      for (code, character) in zip(row, name) { labels[code] = String(character) }
    }
    return labels
  }()
}

public enum Trigger: String, CaseIterable, Codable {
  case leftOption = "左 Option"
  case rightOption = "右 Option"
  case rightCommand = "右 Command"
  case rightControl = "右 Control"
  case fn = "Fn"
  public var code: UInt16 {
    switch self {
    case .leftOption: return 58
    case .rightOption: return 61
    case .rightCommand: return 54
    case .rightControl: return 62
    case .fn: return 63
    }
  }
  public var flag: CGEventFlags {
    switch self {
    case .leftOption, .rightOption: return .maskAlternate
    case .rightCommand: return .maskCommand
    case .rightControl: return .maskControl
    case .fn: return .maskSecondaryFn
    }
  }
  // Device-dependent masks from IOKit/hidsystem/IOLLEvent.h distinguish both sides.
  public var sideMask: UInt64 {
    switch self {
    case .leftOption: return 0x20
    case .rightOption: return 0x40
    case .rightCommand: return 0x10
    case .rightControl: return 0x2000
    case .fn: return flag.rawValue
    }
  }
  var oppositeMask: UInt64 {
    switch self {
    case .leftOption: return 0x40
    case .rightOption: return 0x20
    case .rightCommand: return 0x08
    case .rightControl: return 0x01
    case .fn: return 0
    }
  }
}

public enum Output: String, Codable, CaseIterable, Identifiable {
  case seven = "7"
  case eight = "8"
  case nine = "9"
  case four = "4"
  case five = "5"
  case six = "6"
  case one = "1"
  case two = "2"
  case three = "3"
  case zero = "0"
  case decimal = "."
  case enter = "↵"
  case minus = "−"
  case plus = "+"
  case multiply = "×"
  case divide = "÷"
  public var id: Self { self }
  public static let operators: [Self] = [.minus, .plus, .multiply, .divide]
  public func stroke(mainDigits: Bool) -> Stroke {
    let keypad: [Self: UInt16] = [
      .zero: 82, .one: 83, .two: 84, .three: 85, .four: 86, .five: 87, .six: 88, .seven: 89,
      .eight: 91, .nine: 92, .decimal: 65, .enter: 76, .minus: 78, .plus: 69, .multiply: 67,
      .divide: 75,
    ]
    let main: [Self: UInt16] = [
      .zero: 29, .one: 18, .two: 19, .three: 20, .four: 21, .five: 23, .six: 22, .seven: 26,
      .eight: 28, .nine: 25, .decimal: 47, .enter: 36,
    ]
    if mainDigits, let code = main[self] { return Stroke(code: code, keypad: false) }
    return Stroke(code: keypad[self]!, keypad: true)
  }
}
public struct Stroke: Equatable {
  public let code: UInt16
  public let keypad: Bool
}

public enum Preset: String, Codable, CaseIterable {
  case j = "J"
  case k = "K"
  case d = "D"
  public var mapping: [String: UInt16] {
    let i: Int
    switch self {
    case .j: i = 6
    case .k: i = 7
    case .d: i = 2
    }
    var map: [String: UInt16] = ["0": 49, "↵": 36]
    let rows = KeyTable.rows
    for (row, digits) in [(1, "789"), (2, "456"), (3, "123")] {
      for (offset, digit) in digits.enumerated() { map[String(digit)] = rows[row][i + offset - 1] }
    }
    for (output, row, offset) in [
      (Output.decimal, 3, 2), (.minus, 1, 2), (.plus, 2, 2), (.multiply, 1, 3), (.divide, 3, 3),
    ] where rows[row].indices.contains(i + offset) {
      map[output.rawValue] = rows[row][i + offset]
    }
    return map
  }
}

public enum UnmappedPolicy: String, Codable, CaseIterable {
  case block = "拦截并提示"
  case pass = "照常输入"
  case exit = "退出锁定并输入"
}
public let shortcutModifiers: CGEventFlags = [
  .maskAlternate, .maskCommand, .maskControl, .maskShift, .maskSecondaryFn,
]
public struct Shortcut: Codable, Equatable {
  public var code: UInt16
  public var modifiers: UInt64
  public init(code: UInt16 = 45, modifiers: CGEventFlags = [.maskControl, .maskAlternate]) {
    self.code = code
    self.modifiers = modifiers.intersection(shortcutModifiers).rawValue
  }
  public var label: String {
    let flags = CGEventFlags(rawValue: modifiers)
    let keys: [(CGEventFlags, String)] = [
      (.maskControl, "⌃"), (.maskAlternate, "⌥"), (.maskShift, "⇧"), (.maskCommand, "⌘"),
      (.maskSecondaryFn, "fn "),
    ]
    return keys.filter { flags.contains($0.0) }.map(\.1).joined() + (KeyTable.labels[code] ?? "?")
  }
}
public struct Profile: Codable, Equatable {
  public var enabled = true
  public var trigger = Trigger.leftOption
  public var preset: Preset? = .j
  public var mapping = Preset.j.mapping
  public var mainDigits = false
  public var operatorsEnabled = false
  public var showHUD = true
  public var hudDelayMs = 300
  public var lockEnabled = false
  public var doubleTap = true
  public var shortcut = Shortcut()
  public var idleSeconds = 30
  public var unmapped = UnmappedPolicy.block
  public var exclusions = [
    "com.valvesoftware.steam", "com.parallels.desktop.console", "com.apple.ScreenSharing",
  ]
  public init() {}
  public mutating func select(_ preset: Preset) {
    self.preset = preset
    mapping = preset.mapping
  }
  public mutating func bind(_ output: Output, to code: UInt16) {
    guard KeyTable.labels[code] != nil else { return }
    mapping = mapping.filter { $0.value != code }
    mapping[output.rawValue] = code
    preset = nil
  }
  public func keyLabel(_ output: Output) -> String {
    mapping[output.rawValue].flatMap { KeyTable.labels[$0] } ?? "未绑定"
  }
}
