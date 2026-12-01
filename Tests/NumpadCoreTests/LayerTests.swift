import CoreGraphics
import Foundation
import NumpadCore
import Testing

private let leftOption = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x20)
private let rightOption = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x40)

@Test func defaultRowsUseKeypadCodes() {
  #expect(Profile().trigger == .leftOption)
  var layer = Layer()
  layer.flagsChanged(code: 58, flags: leftOption, now: 1)
  for (key, output) in [
    (4, Output.four), (38, .five), (40, .six), (16, .seven), (32, .eight), (34, .nine), (49, .zero),
  ] {
    let stroke = Disposition.translate(output.stroke(mainDigits: false))
    #expect(layer.keyDown(UInt16(key), flags: leftOption, repeating: false, now: 2) == stroke)
    #expect(layer.keyUp(UInt16(key)) == stroke)
  }
  #expect(Output.five.stroke(mainDigits: false).code == 87)
  #expect(Output.five.stroke(mainDigits: true).code == 23)
  #expect(layer.keyDown(12, flags: leftOption, repeating: false, now: 2) == .pass)
}

@Test func leftAndRightOptionRemainDistinct() throws {
  var profile = Profile()
  var layer = Layer(profile)
  layer.flagsChanged(code: 61, flags: rightOption, now: 1)
  #expect(layer.mode == .idle)
  #expect(layer.keyDown(38, flags: rightOption, repeating: false, now: 1.1) == .pass)
  #expect(layer.keyUp(38) == .pass)

  profile.trigger = .rightOption
  let savedProfile = try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(profile))
  #expect(savedProfile.trigger == .rightOption)
  layer.configure(savedProfile)
  layer.flagsChanged(code: 61, flags: rightOption, now: 2)
  #expect(
    layer.keyDown(38, flags: rightOption, repeating: false, now: 2.1) == .translate(.fiveStroke))
}

@Test func changingModifiersPreservesTheOriginalKeystroke() {
  var layer = Layer()
  let five = Disposition.translate(Output.five.stroke(mainDigits: false))
  #expect(layer.keyDown(38, flags: [], repeating: false, now: 1) == .pass)
  layer.flagsChanged(code: 58, flags: leftOption, now: 2)
  #expect(layer.keyDown(38, flags: leftOption, repeating: true, now: 3) == .pass)
  #expect(layer.keyUp(38) == .pass)
  #expect(
    layer.keyDown(38, flags: leftOption.union(.maskCommand), repeating: false, now: 4) == .pass)
  #expect(layer.keyUp(38) == .pass)
  let bothOptions = leftOption.union(rightOption)
  #expect(layer.keyDown(38, flags: bothOptions, repeating: false, now: 4.5) == .pass)
  #expect(layer.keyUp(38) == .pass)
  #expect(layer.keyDown(38, flags: leftOption, repeating: false, now: 5) == five)
  layer.flagsChanged(code: 58, flags: rightOption, now: 6)
  #expect(layer.mode == .idle)
  #expect(layer.keyDown(38, flags: [], repeating: true, now: 7) == five)
  #expect(layer.keyUp(38) == five)
  #expect(layer.keyDown(38, flags: [], repeating: false, now: 8) == .pass)
}

@Test func pausingReleasesMappedKeys() {
  var layer = Layer()
  layer.flagsChanged(code: 58, flags: leftOption, now: 1)
  _ = layer.keyDown(38, flags: leftOption, repeating: false, now: 2)
  #expect(layer.releaseOutputs() == [Output.five.stroke(mainDigits: false)])
  #expect(layer.mode == .idle)
  #expect(layer.pausedKeyDown(38, repeating: true) == .swallow)
  #expect(layer.keyUp(38) == .swallow)
  #expect(layer.pausedKeyDown(38, repeating: false) == .pass)
  #expect(layer.keyUp(38) == .pass)
  #expect(layer.releaseOutputs().isEmpty)
}

@Test func doubleTapLocksAndEscExits() {
  var profile = Profile()
  profile.lockEnabled = true
  var layer = Layer(profile)
  layer.flagsChanged(code: 58, flags: leftOption, now: 1)
  layer.flagsChanged(code: 58, flags: [], now: 1.05)
  layer.flagsChanged(code: 58, flags: leftOption, now: 1.2)
  layer.flagsChanged(code: 58, flags: [], now: 1.25)
  #expect(layer.mode == .locked)
  #expect(layer.keyDown(12, flags: [], repeating: false, now: 2) == .swallow)
  #expect(layer.keyUp(12) == .swallow)
  #expect(layer.keyDown(53, flags: [], repeating: false, now: 3) == .swallow)
  #expect(layer.keyUp(53) == .swallow)
  #expect(layer.mode == .idle)
}

@Test func shortcutAutoExitAndCustomConflict() {
  var profile = Profile()
  profile.lockEnabled = true
  profile.idleSeconds = 15
  profile.bind(.five, to: 4)
  #expect(profile.preset == nil)
  #expect(profile.keyLabel(.five) == "H")
  #expect(profile.mapping[Output.four.rawValue] == nil)
  var layer = Layer(profile)
  #expect(
    layer.keyDown(45, flags: [.maskControl, .maskAlternate], repeating: false, now: 1) == .swallow)
  #expect(layer.mode == .locked)
  #expect(layer.keyDown(4, flags: [], repeating: false, now: 2) == .translate(.fiveStroke))
  let expiredEarly = layer.expire(now: 16.5)
  let expiredOnTime = layer.expire(now: 17)
  #expect(!expiredEarly)
  #expect(expiredOnTime)
  #expect(layer.keyUp(4) == .translate(.fiveStroke))
}

extension Stroke {
  fileprivate static var fiveStroke: Stroke { Output.five.stroke(mainDigits: false) }
}
